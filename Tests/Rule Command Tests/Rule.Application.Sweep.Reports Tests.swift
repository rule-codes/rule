#if Command && !os(Windows)
    import File_System
    import JSON
    import Rule
    import Rule_Composition
    import Sweep
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Sweep.Reports Tests` {
        static let checks = ["interface", "readme", "coverage", "laws", "conformances"]

        @Test(.timeLimit(.minutes(5)), arguments: checks)
        func `the line of a check holds a key, which the same inputs give twice and a change in the package or beneath it changes`(_ check: Swift.String) async throws {
            let work = try Work()
            defer { work.remove() }
            let first = try #require(try await work.measurement(of: check))
            #expect(!first.key.isEmpty)
            #expect(first.check.contains("\(check):"))
            #expect(first.machine == "machine")
            #expect(first.compiler.contains("Swift version"))
            #expect(try await work.measurement(of: check) == first)

            let changed = try #require(try await work.measurement(of: check, changing: "app"))
            #expect(changed.key != first.key)
            #expect(changed.content != first.content)
            #expect(changed.beneath == first.beneath)

            let beneath = try #require(try await work.measurement(of: check, changing: "leaf"))
            #expect(beneath.key != first.key)
            #expect(beneath.content == first.content)
            #expect(beneath.beneath != first.beneath)
        }

        @Test(.timeLimit(.minutes(5)))
        func `each check has a key of its own, and a repository reached after the deadline has one for each`() async throws {
            let work = try Work()
            defer { work.remove() }
            let measured = try await work.lines()
            #expect(measured.allSatisfy { Swift.String($0.value["state"]) == "green" }, "\(measured)")
            #expect(Swift.Set(Self.checks.map { Self.key(measured[$0]) }).count == Self.checks.count)
            let late = try await work.lines(deadline: 0)
            for check in Self.checks {
                #expect(Swift.String(late[check]?["state"] ?? .null) == "notrun", "\(check)")
                #expect(Self.key(late[check]).isEmpty == false, "\(check)")
            }
        }

        @Test(.timeLimit(.minutes(5)))
        func `the key of each check holds the package from outside at the revision that check resolved`() async throws {
            let work = try Work(outside: "swiftlang/swift-syntax")
            defer { work.remove() }
            let measured = try await work.lines()
            let revisions = ["interface": "a", "readme": "a", "coverage": "b", "laws": "b", "conformances": "c"]
            for (check, revision) in revisions {
                let outside = Swift.String(measured[check]?["measurement"]["outside"] ?? .null)
                #expect(outside == "swiftlang/swift-syntax@\(Swift.String(repeating: revision, count: 40))", "\(check)")
            }
        }

        @Test(.timeLimit(.minutes(5)))
        func `SwiftPM gives the interface, read on main, and the coverage, read on the release form, what is beneath at the sweep's heads`() async throws {
            let work = try Work()
            defer { work.remove() }
            let measured = try await work.lines(resolving: true)
            #expect(measured.allSatisfy { Swift.String($0.value["state"]) == "green" }, "\(measured)")
            for name in ["core", "leaf"] {
                let pinned = try await `Rule.Application.Sweep.Pinned Tests`.run(["git", "rev-parse", "HEAD"], in: "\(work.root)/reportpinned/\(name)")
                #expect(try Rule::Rule.Composition.text(at: File.Path("\(work.root)/interface.\(name)")) == "\(pinned)\n")
                #expect(try Rule::Rule.Composition.text(at: File.Path("\(work.root)/coverage.\(name)")) == "\(pinned)\n")
            }
        }

        @Test(.timeLimit(.minutes(5)))
        func `a README that is not the generated one is made anew, and one that holds a person's text or is generated is not`() async throws {
            let work = try Work()
            defer { work.remove() }
            let made = File(File.Path("\(work.root)/readmes/app.md"))
            _ = try await work.lines()
            #expect(!made.stat.isFile)
            let red = try await work.lines(readme: #"{"state":"red","README-GENERATED":1,"README-INTERFACE-STALE":0,"README-NOTICE":0,"README-HANDWRITTEN":0}"#)
            #expect(Swift.String(red["readme"]?["state"] ?? .null) == "red")
            #expect(try Rule::Rule.Composition.text(at: made.path) == "# app\n")
            _ = try await work.lines(readme: #"{"state":"red","README-GENERATED":1,"README-INTERFACE-STALE":0,"README-NOTICE":0,"README-HANDWRITTEN":1}"#)
            #expect(!made.stat.isFile)
        }

        @Test
        func `the reports' container names its image to the run inside, for the keys`() {
            #expect(Rule.Application.Sweep.Reports(container: "swift:6.4").contained(environment: []).naming)
        }

        static func key(_ line: JSON?) -> Swift.String { Swift.String(line?["measurement"]["key"] ?? .null) }
    }

    extension `Rule.Application.Sweep.Reports Tests` {
        struct Work {
            let root: Swift.String
            let outside: Swift.String

            init(outside: Swift.String = "") throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-reports-key-tests", key: "", suffix: "")
                self.root = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-reports-key-"))"
                self.outside = outside
            }
        }
    }

    extension `Rule.Application.Sweep.Reports Tests`.Work {
        static let packages = [("app", "core"), ("core", "leaf"), ("leaf", "")]

        func remove() { Rule.Application.Sweep.remove(root) }

        func measurement(of check: Swift.String, changing changed: Swift.String = "") async throws -> Sweep::Sweep.Measurement? {
            let line = try #require(try await lines(changing: changed)[check])
            return try Sweep::Sweep.Check(json: line).measurement
        }

        func lines(
            changing changed: Swift.String = "",
            resolving: Swift.Bool = false,
            deadline: Swift.Int = 600,
            readme: Swift.String = #"{"state":"green","README-GENERATED":0,"README-INTERFACE-STALE":0,"README-NOTICE":0}"#
        ) async throws -> [Swift.String: JSON] {
            remove()
            let origin = "\(root)/origin/rule-codes"
            var heads: [Swift.String: Rule.Application.Sweep.Head] = [:]
            for (name, dependency) in Self.packages {
                var sha = try await `Rule.Application.Sweep.Form Tests`.package(name, taking: dependency, in: origin)
                if name == changed {
                    try Rule.Application.Compose.write("public let more = 2\n", at: "\(origin)/\(name)/Sources/\(name)_module/more.swift")
                    sha = try await `Rule.Application.Sweep.Pinned Tests`.commit(in: "\(origin)/\(name)")
                }
                if name == "app", !outside.isEmpty {
                    let manifest = try Rule::Rule.Composition.text(at: File.Path("\(origin)/app/Package.swift"))
                    let taken = "dependencies: [.package(url: \"https://github.com/\(outside)\", from: \"604.0.0\"), .package("
                    try Rule.Application.Compose.write(manifest.replacing("dependencies: [.package(", with: taken), at: "\(origin)/app/Package.swift")
                    sha = try await `Rule.Application.Sweep.Pinned Tests`.commit(in: "\(origin)/app")
                }
                heads[name] = .init(sha: sha)
                for folder in ["reportpinned"] + (name == "app" ? ["reportfleet"] : []) {
                    try await Rule.Application.Sweep.fetch(name, at: .init(sha: sha), into: "\(root)/\(folder)", site: "\(root)/origin")
                }
            }
            let nodes = try await Rule.Application.Sweep.Graph.nodes(fleet: origin, heads: heads, inventory: .init(rows: []))
            let listed = heads.map { JSON.object([("name", .string($0.key)), ("sha", .string($0.value.sha))]) }
            try Rule.Application.Compose.write(JSON.array(listed).serialize(), at: "\(root)/heads.json")
            try Rule.Application.Compose.write(JSON.array(nodes.map(\.json)).serialize(), at: "\(root)/graph.json")
            try Rule.Application.Compose.write(#"{"shards": [["app"]]}"#, at: "\(root)/checks.json")
            try await program("census", resolving ? resolution("interface", scratch: ".build") : pin("a", in: "."))
            try await program(
                "rule",
                """
                case "$2" in
                readme) case "$*" in *--check*) echo '\(readme)' ;; *) echo '# app' ;; esac ;;
                coverage)
                \(resolving ? resolution("coverage", scratch: "\"$5\"") : pin("b", in: "."))
                echo '{"package":"app","state":"green","functions":1,"never executed":0,"lines":1,"lines executed":1,"tests passed":true}' ;;
                laws) echo '{"package":"app","state":"green","protocols":1,"without laws":0,"laws":1,"never executed":0,"absent":0}' ;;
                conformances)
                mkdir -p "$5/conformances/probe"
                \(pin("c", in: "$5/conformances/probe"))
                echo '{"package":"app","state":"green","types":1}' ;;
                esac
                """
            )

            var reports = Rule.Application.Sweep.Reports(
                shard: 1,
                work: root,
                rule: "\(root)/rule",
                census: "\(root)/census",
                deadline: deadline,
                image: "machine"
            )
            try await reports.run()

            var lines: [Swift.String: JSON] = [:]
            for check in `Rule.Application.Sweep.Reports Tests`.checks {
                lines[check] = try JSON.parse(try Rule::Rule.Composition.text(at: File.Path("\(root)/\(check)-1.jsonl")))
            }
            return lines
        }

        private func pin(_ digit: Swift.String, in folder: Swift.String) -> Swift.String {
            guard !outside.isEmpty else { return ":" }
            let revision = Swift.String(repeating: digit, count: 40)
            let pins = #"{"pins":[{"identity":"outside","location":"https://github.com/\#(outside)","state":{"revision":"\#(revision)"}}]}"#
            return "echo '\(pins)' > \"\(folder)/Package.resolved\""
        }

        private func resolution(_ check: Swift.String, scratch: Swift.String) -> Swift.String {
            """
            swift package --scratch-path \(scratch) resolve >&2 || exit 2
            for name in core leaf; do git -C \(scratch)/checkouts/$name rev-parse HEAD > '\(root)'/\(check).$name; done
            """
        }

        private func program(_ name: Swift.String, _ body: Swift.String) async throws {
            try Rule.Application.Compose.write("#!/bin/sh\n\(body)\n", at: "\(root)/\(name)")
            _ = try await `Rule.Application.Sweep.Pinned Tests`.run(["chmod", "+x", "\(root)/\(name)"], in: root)
        }
    }
#endif
