#if Command
    import Rule
    import Testing

    @testable import Rule_Fork

    @Suite struct `Rule.Fork.Closure Tests` {
        typealias Closure = Rule.Fork.Closure
        typealias Upstream = Closure.Upstream

        static let root = """
            // swift-tools-version: 6.0
            import PackageDescription

            let package = Package(
              name: "root",
              dependencies: [
                .package(url: "https://github.com/outside/a", from: "1.0.0"),
                // .package(url: "https://github.com/outside/commented", from: "1.0.0"),
                .package(url: "https://github.com/swiftlang/swift-syntax", "509.0.0"..<"605.0.0"),
              ],
              targets: [
                .target(name: "Root", dependencies: [.product(name: "A", package: "a")]),
                .macro(name: "RootMacros", dependencies: [.product(name: "SwiftSyntaxMacros", package: "swift-syntax")]),
                .testTarget(name: "RootTests", dependencies: ["Root", .target(name: "Root")]),
              ]
            )

            #if !os(WASI)
              package.dependencies.append(
                .package(url: "https://github.com/outside/b.git", from: "0.2.0")
              )
              package.targets.append(
                .testTarget(name: "RootMacroTests", dependencies: [.product(name: "B", package: "b")])
              )
            #endif
            """

        static func package(
            _ name: Swift.String,
            library: [Swift.String] = [],
            tests: [Swift.String] = [],
            _ sources: Swift.String...
        ) -> Closure.Package {
            func products(_ names: [Swift.String]) -> Swift.String {
                names.map { ".product(name: \"\($0.uppercased())\", package: \"\($0)\")" }.joined(separator: ", ")
            }
            let packages = (library + tests).map { ".package(url: \"https://github.com/outside/\($0)\", from: \"1.0.0\")" }
            let target = name.uppercased()
            let manifest = """
                let package = Package(
                  name: "\(name)",
                  dependencies: [\(packages.joined(separator: ", "))],
                  targets: [
                    .target(name: "\(target)", dependencies: [\(products(library))]),
                    .testTarget(name: "\(target)Tests", dependencies: ["\(target)", \(products(tests))]),
                  ]
                )
                """
            var files: [Swift.String: Swift.String] = [:]
            for (index, text) in sources.enumerated() { files["Sources/\(target)/File\(index).swift"] = text }
            return .init(manifest: manifest, files: files)
        }

        static func closure(
            noticed: [Swift.String] = [],
            forked: Swift.Set<Swift.String> = [],
            _ packages: [Swift.String: Closure.Package]
        ) throws -> Closure {
            Closure(
                upstream: try #require(Upstream("outside/root")),
                noticed: Swift.Set(noticed.compactMap(Upstream.init)),
                package: { packages[$0.name] },
                fork: { forked.contains($0.name) ? $0.fork : nil }
            )
        }

        static func standing(of name: Swift.String, in closure: Closure) -> Closure.Standing? {
            closure.entries.first { $0.upstream.name == name }?.standing
        }

        @Test func `an upstream is read from owner and name, an address or an SSH address`() throws {
            let short = try #require(Upstream("pointfreeco/swift-dependencies"))
            #expect(short.address == "https://github.com/pointfreeco/swift-dependencies")
            #expect(short.fork == "rule-forks/pointfreeco-swift-dependencies")
            #expect(Upstream("https://github.com/pointfreeco/swift-dependencies.git/") == short)
            #expect(Upstream("git@github.com:PointFree/Swift-Dependencies.git")?.repository.description == "PointFree/Swift-Dependencies")
            #expect(Upstream("swift-dependencies") == nil)
        }

        @Test func `a new fork keeps the owner in its name, unless Apple owns the upstream or its licence is BSD-3`() throws {
            let bsd = "Redistributions of source\n  code must retain this notice.\nNeither the name\nof the owner may be used."
            let apple = try #require(Upstream("apple/swift-nio"))
            let other = try #require(Upstream("outside/box"))
            #expect(apple.fork == "rule-forks/swift-nio")
            #expect(try #require(Upstream("swiftlang/swift-subprocess")).fork == "rule-forks/swiftlang-swift-subprocess")
            #expect(other.fork(under: "MIT License") == "rule-forks/outside-box")
            #expect(other.fork(under: "Redistributions of source code must retain this notice.") == "rule-forks/outside-box")
            #expect(other.fork(under: bsd) == "rule-forks/box")
            var a = Self.package("a", "")
            a.licence = bsd
            let closure = try Self.closure(["root": Self.package("root", library: ["a"], "@_exported import A"), "a": a])
            #expect(closure.report.contains("outside/a: to fork as rule-forks/a:"))
        }

        @Test(arguments: ["apple-swift-nio", "swift-nio"])
        func `a fork is found by the upstream it states, whatever its name`(name: Swift.String) throws {
            let inventory = Rule.Inventory(rows: [
                .init(repository: .init(owner: "rule-forks", name: name), kind: "fork", upstream: "https://github.com/apple/swift-nio"),
                .init(repository: .init(owner: "rule-forks", name: "old"), archived: true, kind: "fork", upstream: "https://github.com/outside/old"),
                .init(repository: .init(owner: "rule-codes", name: "box"), kind: "atom", upstream: "https://github.com/outside/box"),
            ])
            #expect(Closure.forks(in: inventory) == [try #require(Upstream("apple/swift-nio")): "rule-forks/\(name)"])
        }

        @Test func `a manifest's dependencies are read with what needs them, comments left out`() {
            let edges = Closure.edges(in: Self.root)
            #expect(edges.map(\.upstream.repository.description) == ["outside/a", "swiftlang/swift-syntax", "outside/b"])
            #expect(edges.map(\.need) == [.library, .library, .tests])
        }

        @Test(arguments: [
            ("@_exported import A", "re-exports it"),
            ("public import A", "imports it publicly"),
            ("import A\npublic func f(_ value: [Seen]) {}", "has its Seen in the public API"),
            ("import A\npublic struct S { public var value: Seen? }", "has its Seen in the public API"),
            ("import A\npublic let value = Seen()", "has its Seen in the public API"),
            ("import A\npublic protocol P { func f() -> Seen }", "has its Seen in the public API"),
            ("import A\npublic enum E { case one(Seen) }", "has its Seen in the public API"),
            ("import A\npublic struct S {}\nextension S: Seen {}", "has its Seen in the public API"),
            ("import A\nextension Seen { public func f() {} }", "has its Seen in the public API"),
            ("import A\npublic typealias Mine = A.Seen", "has its A in the public API"),
            ("#if canImport(A)\nimport A\npublic func f() -> Seen { Seen() }\n#endif", "has its Seen in the public API"),
        ])
        func `a package that users can notice is to fork, and the sign is named`(source: Swift.String, sign: Swift.String) throws {
            let closure = try Self.closure([
                "root": Self.package("root", library: ["a"], source), "a": Self.package("a", "public struct Seen {}"),
            ])
            #expect(closure.wanted.map(\.upstream.name) == ["a"])
            #expect(closure.entries.map(\.use.words) == ["outside/root \(sign)"])
        }

        @Test(arguments: [
            "import A\npublic func f() { _ = Seen() }",
            "import A\nfunc f(_ value: Seen) {}",
            "import A\npublic struct S { private let value: Seen }",
            "import A\nstruct S {}\nextension S: Seen {}",
            "import A\n@_spi(Internals) public func f(_ value: Seen) {}",
            "import A\npublic struct Seen {}\npublic func f(_ value: Seen) {}",
            "internal import A\npublic func f() {}",
            "",
        ])
        func `a package that only the own code uses is to take out`(source: Swift.String) throws {
            let closure = try Self.closure([
                "root": Self.package("root", library: ["a"], source),
                "a": Self.package("a", library: ["c"], "@_exported import C\npublic struct Seen {}"), "c": Self.package("c", ""),
            ])
            #expect(closure.entries.map(\.upstream.name) == ["a"])
            #expect(closure.entries.map(\.standing) == [.removed])
            #expect(closure.wanted.isEmpty)
        }

        @Test func `a package whose behaviour is stated to reach users is to fork`() throws {
            let packages = [
                "root": Self.package("root", library: ["a"], "import A"), "a": Self.package("a", "public func report() {}"),
            ]
            #expect(try Self.closure(packages).wanted.isEmpty)
            #expect(try Self.closure(noticed: ["outside/a"], packages).wanted.map(\.upstream.name) == ["a"])
        }

        @Test func `a type that a package re-exports from another counts as its own`() throws {
            let closure = try Self.closure([
                "root": Self.package("root", library: ["a"], "import A\npublic func f() -> Deep {}"),
                "a": Self.package("a", library: ["c"], "@_exported import C"), "c": Self.package("c", "public struct Deep {}"),
            ])
            #expect(closure.wanted.map(\.upstream.name) == ["c", "a"])
        }

        @Test func `a package that only the tests use stays the original`() throws {
            let closure = try Self.closure([
                "root": Self.package("root", tests: ["b"], ""), "b": Self.package("b", library: ["c"], "@_exported import C"),
                "c": Self.package("c", ""),
            ])
            #expect(closure.entries.map(\.standing) == [.original])
            #expect(closure.wanted.isEmpty)
        }

        @Test func `a package of the tests that brings in the original of a fork is forked too, with what its users notice`() throws {
            let closure = try Self.closure([
                "root": Self.package("root", library: ["a"], tests: ["b", "e"], "@_exported import A"), "a": Self.package("a", ""),
                "b": Self.package("b", library: ["c"], "@_exported import C"),
                "c": Self.package("c", library: ["a"], "@_exported import A"), "e": Self.package("e", ""),
            ])
            #expect(closure.wanted.map(\.upstream.name) == ["a", "c", "b"])
            #expect(Self.standing(of: "e", in: closure) == .original)
            #expect(closure.report.contains("only the tests of outside/root use it, and it brings in outside/a"))
        }

        @Test func `the tests use the fork of a package where there is one, and what brings in its original is forked too`() throws {
            let closure = try Self.closure(
                forked: ["b"],
                [
                    "root": Self.package("root", tests: ["e", "c", "b"], ""), "b": Self.package("b", ""),
                    "c": Self.package("c", library: ["b"], "@_exported import B"), "e": Self.package("e", ""),
                ]
            )
            #expect(Self.standing(of: "b", in: closure) == .forked("rule-forks/outside-b"))
            #expect(closure.wanted.map(\.upstream.name) == ["c"])
            #expect(Self.standing(of: "e", in: closure) == .original)
        }

        @Test func `a package of the tests that brings in only what is taken out stays the original`() throws {
            let closure = try Self.closure([
                "root": Self.package("root", library: ["a"], tests: ["b"], "import A"), "a": Self.package("a", ""),
                "b": Self.package("b", library: ["a"], "@_exported import A"),
            ])
            #expect(Self.standing(of: "a", in: closure) == .removed)
            #expect(Self.standing(of: "b", in: closure) == .original)
        }

        @Test func `the strongest use of a package counts, and it stands before what needs it`() throws {
            let closure = try Self.closure(
                forked: ["c"],
                [
                    "root": Self.package("root", library: ["c", "a"], "import C\n@_exported import A"),
                    "a": Self.package("a", library: ["c", "d"], "@_exported import C\n@_exported import D"),
                    "c": Self.package("c", library: ["d"], "@_exported import D"), "d": Self.package("d", ""),
                ]
            )
            #expect(closure.entries.map(\.upstream.name) == ["d", "c", "a"])
            #expect(Self.standing(of: "c", in: closure) == .forked("rule-forks/outside-c"))
            #expect(closure.wanted.map(\.upstream.name) == ["d", "a"])
        }

        @Test func `a package rule.codes never forks is not wanted, and one that cannot be read is not judged`() throws {
            let closure = try Self.closure(["root": .init(manifest: Self.root, files: ["Sources/Root/File.swift": "@_exported import A"])])
            #expect(closure.entries.map(\.upstream.name) == ["a", "swift-syntax", "b"])
            #expect(closure.entries.map(\.standing) == [.unread, .replaced("coupled to the toolchain"), .unread])
            #expect(
                closure.report.hasSuffix(
                    "3 packages beneath outside/root: 0 to fork, 0 forked, 0 to take out, 0 original in tests, 0 kept as the original, 1 not forked, 2 not judged"
                )
            )
        }

        static func manifest(_ name: Swift.String, _ dependencies: [Swift.String]) -> Closure.Package {
            let packages = dependencies.map { ".package(url: \"https://github.com/\($0)\", from: \"1.0.0\")" }.joined(separator: ", ")
            let names = dependencies.map { Swift.String($0.split(separator: "/")[1]) }
            let products = names.map { ".product(name: \"\($0)\", package: \"\($0)\")" }.joined(separator: ", ")
            let sources = names.map { "public import \($0.replacing("-", with: "_"))\n" }.joined()
            return .init(
                manifest: "let package = Package(name: \"\(name)\", dependencies: [\(packages)], targets: [.target(name: \"\(name)\", dependencies: [\(products)])])",
                files: ["Sources/\(name)/File.swift": sources + "public struct Value {}\n"]
            )
        }

        static func apple(_ packages: [Swift.String: [Swift.String]], forked: Swift.Set<Swift.String>) throws -> Closure {
            Closure(
                upstream: try #require(Upstream("outside/root")),
                package: { node in packages[node.repository.description].map { Self.manifest(node.name, $0) } },
                fork: { forked.contains($0.repository.description) ? $0.fork : nil }
            )
        }

        @Test func `a package whose fork would only keep its code stays the original, with what it brings in`() throws {
            let closure = try Self.apple(
                [
                    "outside/root": ["apple/swift-certificates", "apple/swift-asn1", "apple/swift-nio"],
                    "apple/swift-certificates": ["apple/swift-crypto", "apple/swift-asn1"], "apple/swift-crypto": ["apple/swift-asn1"],
                    "apple/swift-asn1": [], "apple/swift-nio": [],
                ],
                forked: ["apple/swift-asn1", "apple/swift-nio"]
            )
            #expect(Self.standing(of: "swift-certificates", in: closure) == Closure.kept["apple/swift-certificates"].map(Closure.Standing.kept))
            #expect(Self.standing(of: "swift-asn1", in: closure) == .kept("which apple/swift-certificates brings in"))
            #expect(Self.standing(of: "swift-nio", in: closure) == .forked("rule-forks/swift-nio"))
            #expect(Self.standing(of: "swift-crypto", in: closure) == nil)
            #expect(closure.wanted.isEmpty)
            #expect(closure.report.contains("2 kept as the original"))
        }

        @Test func `such a package is to fork when it brings in the original of a package that is taken as a fork`() throws {
            let closure = try Self.apple(
                [
                    "outside/root": ["apple/swift-crypto", "outside/other"], "outside/other": ["apple/swift-asn1"],
                    "apple/swift-crypto": ["apple/swift-asn1"], "apple/swift-asn1": [],
                ],
                forked: ["apple/swift-asn1", "outside/other"]
            )
            #expect(Self.standing(of: "swift-crypto", in: closure) == .wanted)
            #expect(Self.standing(of: "swift-asn1", in: closure) == .forked("rule-forks/swift-asn1"))
            #expect(closure.report.contains("it brings in apple/swift-asn1, which is taken as a fork"))
        }
    }
#endif
