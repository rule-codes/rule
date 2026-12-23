#if Command
    import File_System
    import JSON
    import Package_Manager_Model
    import Rule
    import Rule_Composition
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Errors Tests` {
        typealias Found = Rule.Application.Errors.Found

        static func targets() throws -> [Rule.Application.Errors.Target] {
            Rule.Application.Errors.Target.ordered(
                try JSON.parse(
                    """
                    {"targets": [
                    {"name": "High Tests", "type": "test", "dependencies": [{"byName": ["High", null]}]},
                    {"name": "High", "type": "regular", "dependencies": [{"byName": ["Low", null]}, {"product": ["Other", "other", null, null]}]},
                    {"name": "Low", "type": "regular", "dependencies": []},
                    {"name": "Side", "type": "regular", "dependencies": []},
                    {"name": "Free", "type": "regular", "dependencies": []},
                    {"name": "Free Tests", "type": "test", "dependencies": [{"target": ["Free", null]}]},
                    {"name": "Tool", "type": "plugin", "dependencies": []}
                    ]}
                    """
                )
            )
        }

        @Test func `each target comes after the ones below it, and a plugin is left out`() throws {
            #expect(try Self.targets().map(\.name) == ["Low", "Side", "Free", "High", "Free Tests", "High Tests"])
        }

        @Test func `errors in two targets and in a test target are named in one run, and what stands on a broken target is not judged`() async throws {
            let low = "2\t\u{1B}[1m/p/Sources/Low/Low.swift:1:28: \u{1B}[0m\u{1B}[0;1;31merror: \u{1B}[0m\u{1B}[1mcannot convert return expression"
            let side = "error: /p/Sources/Side/Side.swift:1:8 unable to resolve module dependency: 'Missing'\nerror: SwiftDriver Side normal arm64 failed"
            let tests = "/p/Tests/Free Tests/Free Tests.swift:3:34: error: cannot convert value of type 'Int'"
            var asked: [Swift.String?] = []
            let found = try await Found(try Self.targets(), root: "/p") { target throws(Rule::Rule.Error) in
                asked.append(target)
                switch target {
                case nil: return (1, "0\t[1 / 9] Other\n7\t[4 / 9] Low\n8\t\(side)")
                case "Low": return (1, "\(low)\n\(low)")
                case "Side": return (1, side)
                case "Free Tests": return (1, tests)
                default: return (0, "")
                }
            }
            #expect(asked == [nil, "Low", "Free", "Free Tests"])
            #expect(
                found.lines == [
                    "Sources/Side/Side.swift:1:8: unable to resolve module dependency: 'Missing'",
                    "Sources/Low/Low.swift:1:28: cannot convert return expression",
                    "Tests/Free Tests/Free Tests.swift:3:34: cannot convert value of type 'Int'",
                    "High: not judged, because Low below it does not compile",
                    "High Tests: not judged, because High below it does not compile",
                    "3 errors in 6 targets, 2 not judged, in 0 s, 7 s of them before the first target of the package",
                ]
            )
        }

        @Test func `a build that passes is not repeated, and one that fails without a named file is no clean one`() async throws {
            let clean = try await Found(try Self.targets(), root: "/p") { target throws(Rule::Rule.Error) in
                #expect(target == nil)
                return (0, "")
            }
            #expect(clean.isClean)
            let failed = try await Found(try Self.targets(), root: "/p") { target throws(Rule::Rule.Error) in (target == nil ? 1 : 0, "") }
            #expect(failed.errors == ["each target compiles by itself, and the build of all of them exited with 1"])
        }

        @Test func `when the time to name further errors ends, the errors found so far and each target not looked at are named`() async throws {
            let start = Swift.ContinuousClock.now
            var minutes = 0
            let bound = Found.Bound(started: start) { start + .seconds(minutes * 60) }
            var asked: [Swift.String?] = []
            let found = try await Found(try Self.targets(), root: "/p", bound: bound) { target throws(Rule::Rule.Error) in
                asked.append(target)
                guard target != nil else { return (1, "/p/Sources/Side/Side.swift:1:8: error: no module 'Missing'") }
                minutes += 6
                return (0, "")
            }
            #expect(asked == [nil, "Low", "Free"])
            #expect(found.errors == ["Sources/Side/Side.swift:1:8: no module 'Missing'"])
            #expect(
                found.unjudged == ["High", "Free Tests", "High Tests"].map { "\($0): not looked at, because the time to name further errors ended" }
            )
            #expect(!found.isClean)
        }

        @Test func `naming further errors ends ten minutes after the failed build, and not later than 25 after the start`() {
            let start = Swift.ContinuousClock.now
            let bound = Found.Bound(started: start)
            #expect(bound.deadline(failed: start + .seconds(480)) == start + .seconds(1080))
            #expect(bound.deadline(failed: start + .seconds(1200)) == start + .seconds(1500))
        }

        static func member(_ name: Package.Name, on below: [(package: Package.Name, product: Package.Product.Name)] = []) -> Rule::Rule.Composition.Member {
            let source = Package.Target.Name(_unchecked: "\(name) source")
            return .init(
                name: name,
                checkout: File.Directory("/checkouts/member"),
                entries: ["Package.swift", "Sources", "Tests"],
                manifest: .init(
                    name: name,
                    toolsVersion: .init(major: 6, minor: 4, patch: 0),
                    dependencies: below.map { .init(source: .fileSystem(identity: .init("\($0.package)"), path: "/checkouts/member")) },
                    products: [.init(name: .init(_unchecked: "\(name) product"), kind: .library(.automatic), targets: [source])],
                    targets: [
                        .init(name: source, kind: .regular, dependencies: below.map { .product(name: $0.product, package: $0.package) }),
                        .init(name: "Shared Tests", kind: .test, dependencies: [.target(name: source)]),
                    ]
                )
            )
        }

        @Test func `an error in each of two users of a changed package is named in one run`() async throws {
            let composition = try Rule::Rule.Composition([
                Self.member("server", on: [("changed", "changed product")]),
                Self.member("tool", on: [("changed", "changed product")]),
                Self.member("changed"),
                Self.member("other"),
            ])
            let targets = Rule.Application.Errors.Target.ordered(composition, judging: ["changed", "server", "tool"])
            #expect(
                targets.map(\.name) == [
                    "changed source", "changed Shared Tests", "server source", "tool source", "server Shared Tests", "tool Shared Tests",
                ]
            )
            let server = "/c/packages/server/Sources/server source/A.swift:3:9: error: value of type 'Changed' has no member 'old'"
            let tool = "/c/packages/tool/Sources/tool source/B.swift:7:1: error: missing argument for parameter 'new' in call"
            let found = try await Found(targets, root: "/c/packages") { target throws(Rule::Rule.Error) in
                switch target {
                case nil, "server source": (1, server)
                case "tool source": (1, tool)
                default: (0, "")
                }
            }
            #expect(
                found.errors == [
                    "server/Sources/server source/A.swift:3:9: value of type 'Changed' has no member 'old'",
                    "tool/Sources/tool source/B.swift:7:1: missing argument for parameter 'new' in call",
                ]
            )
            #expect(found.unjudged.count == 2)
        }

        @Test func `a manifest that names a changed package by address or by folder is a user`() {
            #expect(Found.names(any: ["sql"], in: #".package(url: "https://github.com/rule-codes/SQL.git", branch: "main"),"#))
            #expect(Found.names(any: ["sql"], in: ".package(\n    url: \"https://github.com/rule-codes/sql\",\n    branch: \"main\")"))
            #expect(Found.names(any: ["sql"], in: #".package(path: "../sql")"#))
            #expect(!Found.names(any: ["sql"], in: #".package(url: "https://github.com/rule-codes/sql-lite", branch: "main")"#))
            #expect(!Found.names(any: ["sql"], in: #".product(name: "SQL", package: "sql")"#))
        }
    }
#endif
