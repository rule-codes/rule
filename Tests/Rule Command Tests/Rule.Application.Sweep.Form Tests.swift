#if Command && !os(Windows)
    import File_System
    import Git
    import Rule
    import Rule_Composition
    import Rule_Sweep
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Sweep.Form Tests` {
        @Test
        func `the key of a live result is the key of the same package from a frozen list that holds it and what is beneath it`() async throws {
            let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-form-tests", key: "", suffix: "")
            let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-form-"))"
            defer { Rule.Application.Sweep.remove(work) }
            var live: [Swift.String: Rule.Application.Sweep.Head] = [:]
            for (name, dependency) in [("app", "core"), ("core", "leaf"), ("leaf", ""), ("unrelated", "")] {
                live[name] = .init(sha: try await Self.package(name, taking: dependency, in: "\(work)/live"))
            }
            let frozen = live.filter { $0.key != "unrelated" }
            for (name, head) in frozen {
                try await Rule.Application.Sweep.fetch(name, at: .init(sha: head.sha, owner: "live"), into: "\(work)/frozen", site: work)
            }

            let first = try await Self.measurement(of: "app", in: "\(work)/live", at: live)
            let second = try await Self.measurement(of: "app", in: "\(work)/frozen", at: frozen)

            #expect(first.content == second.content)
            #expect(first.beneath == second.beneath)
            let tree = try await Self.run(["git", "rev-parse", "HEAD^{tree}"], in: "\(work)/live/app")
            #expect(first.content.hasPrefix("\(tree):"))
            #expect(first.beneath.keys.sorted() == ["core", "leaf"])
        }

        @Test
        func `the release form is the same when it is derived twice`() async throws {
            let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-form-tests", key: "", suffix: "")
            let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-form-"))"
            defer { Rule.Application.Sweep.remove(work) }
            let sha = try await Self.package("app", taking: "core", in: "\(work)/live")
            var trees: [Swift.String] = []
            for folder in ["first", "second"] {
                try await Rule.Application.Sweep.fetch("app", at: .init(sha: sha, owner: "live"), into: "\(work)/\(folder)", site: work)
                let root = "\(work)/\(folder)/app"
                let commit = try Rule.Application.Sweep.Form.apply(to: root)
                #expect(try Rule.Application.Sweep.Form.apply(to: root) == commit)
                for reference in ["refs/heads/main", "refs/tags/0.1.0"] {
                    #expect(try await Self.run(["git", "rev-parse", reference], in: root) == commit.description)
                }
                trees.append(try await Self.run(["git", "rev-parse", "HEAD^{tree}"], in: root))
                let manifest = try Rule::Rule.Composition.text(at: File.Path("\(root)/Package.swift"))
                #expect(manifest.contains(".upToNextMinor(from: \"0.1.0\")"))
                #expect(!manifest.contains("branch:"))
            }
            #expect(trees.first == trees.last)
        }

        @Test
        func `SwiftPM resolves the release form of a package from mirrors in the release form`() async throws {
            let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-form-tests", key: "", suffix: "")
            let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-form-"))"
            defer { Rule.Application.Sweep.remove(work) }
            var heads: [Swift.String: Rule.Application.Sweep.Head] = [:]
            for (name, dependency) in [("app", "core"), ("core", "leaf"), ("leaf", "")] {
                heads[name] = .init(sha: try await Self.package(name, taking: dependency, in: "\(work)/origin/rule-codes"))
            }
            try await Rule.Application.Sweep.fetch("app", at: .init(sha: heads["app"]?.sha ?? ""), into: "\(work)/root", site: "\(work)/origin")
            let root = "\(work)/root/app"
            let pinned = Rule.Application.Sweep.Pinned(
                heads: heads,
                graph: [
                    "core": .init(name: "core", kind: nil, files: 0, dependencies: ["leaf"])
                ],
                directory: "\(work)/pinned"
            )

            try await pinned.pin(root, to: ["core"], site: "\(work)/origin")
            try Rule.Application.Sweep.Form.apply(to: root)
            _ = try await Self.run(["swift", "package", "resolve"], in: root)

            let resolved = try Rule::Rule.Composition.text(at: File.Path("\(root)/Package.resolved"))
            #expect(resolved.contains("\"0.1.0\""))
            #expect(try Rule.Application.Sweep.Pinned.mismatch(in: "\(root)/.build/checkouts", at: heads, mirrors: pinned.directory) == nil)
        }
    }

    extension `Rule.Application.Sweep.Form Tests` {
        static func package(_ name: Swift.String, taking dependency: Swift.String, in directory: Swift.String) async throws -> Swift.String {
            let root = "\(directory)/\(name)"
            let module = "\(name)_module"
            let taken = dependency.isEmpty ? "" : ".package(url: \"https://github.com/rule-codes/\(dependency)\", branch: \"main\")"
            let product = dependency.isEmpty ? "" : ".product(name: \"\(dependency)_module\", package: \"\(dependency)\")"
            try Rule.Application.Compose.make("\(root)/Sources/\(module)")
            try Rule.Application.Compose.write(
                """
                // swift-tools-version: 6.4
                import PackageDescription

                let package = Package(
                    name: "\(name)",
                    products: [.library(name: "\(module)", targets: ["\(module)"])],
                    dependencies: [\(taken)],
                    targets: [.target(name: "\(module)", dependencies: [\(product)])]
                )

                """,
                at: "\(root)/Package.swift"
            )
            try Rule.Application.Compose.write("public let \(name) = 1\n", at: "\(root)/Sources/\(module)/\(module).swift")
            _ = try await Self.run(["git", "init", "--quiet", "--initial-branch", "main"], in: root)
            return try await `Rule.Application.Sweep.Pinned Tests`.commit(in: root)
        }

        static func run(_ command: [Swift.String], in directory: Swift.String) async throws -> Swift.String {
            try await `Rule.Application.Sweep.Pinned Tests`.run(command, in: directory)
        }

        static func measurement(
            of name: Swift.String,
            in fleet: Swift.String,
            at heads: [Swift.String: Rule.Application.Sweep.Head]
        ) async throws -> (content: Swift.String, beneath: [Swift.String: Swift.String]) {
            let nodes = try await Rule.Application.Sweep.Graph.nodes(fleet: fleet, heads: heads, inventory: .init(rows: []))
            let graph = Dictionary(nodes.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
            let subject = try #require(Rule::Rule.Sweep.Subject(name, in: graph))
            return (subject.content, subject.beneath)
        }
    }
#endif
