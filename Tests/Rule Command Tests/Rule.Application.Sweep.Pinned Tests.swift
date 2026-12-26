#if Command && !os(Windows)
    import File_System
    import Rule
    import Rule_Composition
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Sweep.Pinned Tests` {
        @Test
        func `the closure holds every listed package beneath the ones named, and no other`() {
            let pinned = Rule.Application.Sweep.Pinned(
                heads: ["a": .init(sha: ""), "b": .init(sha: ""), "c": .init(sha: ""), "d": .init(sha: "")],
                graph: [
                    "a": .init(name: "a", kind: nil, files: 0, dependencies: ["b", "unlisted"]),
                    "b": .init(name: "b", kind: nil, files: 0, dependencies: ["c"]),
                ],
                directory: ""
            )

            #expect(pinned.closure(of: ["a"]) == ["a", "b", "c"])
        }

        @Test
        func `a dependency that moves after it was pinned resolves at its listed commit`() async throws {
            let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-pinned-tests", key: "", suffix: "")
            let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-pinned-"))"
            defer { Rule.Application.Sweep.remove(work) }
            let dependency = "\(work)/origin/rule-codes/leaf"
            let root = "\(work)/top"
            try Rule.Application.Compose.make("\(dependency)/Sources/Leaf")
            try Rule.Application.Compose.make("\(root)/Sources/Top")
            try Rule.Application.Compose.write(Self.manifest("leaf", target: "Leaf"), at: "\(dependency)/Package.swift")
            try Rule.Application.Compose.write("public let leaf = 1\n", at: "\(dependency)/Sources/Leaf/Leaf.swift")
            try Rule.Application.Compose.write(
                Self.manifest("top", target: "Top", dependency: ".package(url: \"https://github.com/rule-codes/leaf\", branch: \"main\")"),
                at: "\(root)/Package.swift"
            )
            try Rule.Application.Compose.write("public let top = 1\n", at: "\(root)/Sources/Top/Top.swift")
            _ = try await Self.run(["git", "init", "--quiet", "--initial-branch", "main"], in: dependency)
            let listed = try await Self.commit(in: dependency)
            let pinned = Rule.Application.Sweep.Pinned(
                heads: ["leaf": .init(sha: listed)],
                graph: [:],
                directory: "\(work)/pinned"
            )

            try await pinned.pin(root, to: ["leaf"], site: "\(work)/origin")
            try Rule.Application.Compose.write("public let leaf = 2\n", at: "\(dependency)/Sources/Leaf/Leaf.swift")
            let moved = try await Self.commit(in: dependency)
            _ = try await Self.run(["swift", "package", "resolve"], in: root)

            let resolved = try Rule::Rule.Composition.text(at: File.Path("\(root)/Package.resolved"))
            #expect(resolved.contains(listed))
            #expect(!resolved.contains(moved))
            #expect(try Rule.Application.Sweep.Pinned.mismatch(in: "\(root)/.build/checkouts", at: pinned.heads) == nil)
            #expect(
                try Rule.Application.Sweep.Pinned.mismatch(in: "\(root)/.build/checkouts", at: ["leaf": .init(sha: moved)])
                    == "leaf is at \(listed.prefix(7)), not \(moved.prefix(7))"
            )

            try pinned.unpin(root)
            #expect(!File.System.Stat.exists(at: File.Path("\(root)/.swiftpm/configuration/mirrors.json")))
        }

        @Test
        func `a dependency taken from another repository of the same name is not judged`() async throws {
            let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-pinned-tests", key: "", suffix: "")
            let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-pinned-"))"
            defer { Rule.Application.Sweep.remove(work) }
            let checkout = "\(work)/checkouts/leaf"
            try Rule.Application.Compose.make(checkout)
            try Rule.Application.Compose.write("leaf\n", at: "\(checkout)/leaf.txt")
            _ = try await Self.run(["git", "init", "--quiet", "--initial-branch", "main"], in: checkout)
            let taken = try await Self.commit(in: checkout)
            let listed = Swift.String(repeating: "0", count: 40)
            let heads: [Swift.String: Rule.Application.Sweep.Head] = ["leaf": .init(sha: listed)]
            func mismatch(taking location: Swift.String) throws -> Swift.String? {
                try Rule.Application.Compose.write(
                    "{\"object\": {\"dependencies\": [{\"subpath\": \"leaf\", \"packageRef\": {\"location\": \"\(location)\"}}]}}\n",
                    at: "\(work)/workspace-state.json"
                )
                return try Rule.Application.Sweep.Pinned.mismatch(in: "\(work)/checkouts", at: heads)
            }
            let owner = Rule.Application.Sweep.Head(sha: listed).owner
            let moved = "leaf is at \(taken.prefix(7)), not \(listed.prefix(7))"

            #expect(try mismatch(taking: "https://github.com/apple/leaf.git") == nil)
            #expect(try mismatch(taking: "https://github.com/\(owner)/leaf.git") == moved)
            #expect(try mismatch(taking: "https://github.com/\(owner)/leaf") == moved)
            #expect(try mismatch(taking: "\(work)/fleet/leaf") == moved)
        }

        @Test
        func `the package of tests in the folder Tests resolves at the listed commits too`() async throws {
            let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-pinned-tests", key: "", suffix: "")
            let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-pinned-"))"
            defer { Rule.Application.Sweep.remove(work) }
            var heads: [Swift.String: Rule.Application.Sweep.Head] = [:]
            for (name, dependency) in [("top", "leaf"), ("leaf", "")] {
                heads[name] = .init(sha: try await `Rule.Application.Sweep.Form Tests`.package(name, taking: dependency, in: "\(work)/origin/rule-codes"))
            }
            let root = "\(work)/origin/rule-codes/top"
            try Rule.Application.Compose.make("\(root)/Tests/Nested")
            try Rule.Application.Compose.write("import top_module\n", at: "\(root)/Tests/Nested/Nested.swift")
            try Rule.Application.Compose.write(
                """
                // swift-tools-version: 6.4
                import PackageDescription

                let package = Package(
                    name: "testing",
                    dependencies: [.package(path: "..")],
                    targets: [.target(name: "Nested", dependencies: [.product(name: "top_module", package: "top")], path: "Nested")]
                )

                """,
                at: "\(root)/Tests/Package.swift"
            )
            let pinned = Rule.Application.Sweep.Pinned(heads: heads, graph: [:], directory: "\(work)/pinned")

            try await pinned.pin(root, to: ["leaf"], site: "\(work)/origin")
            try Rule.Application.Sweep.Form.apply(to: root)
            _ = try await Self.run(["swift", "package", "--package-path", "Tests", "--scratch-path", "\(work)/scratch", "resolve"], in: root)

            #expect(File.System.Stat.exists(at: File.Path("\(work)/scratch/checkouts/leaf")))
            #expect(try Rule.Application.Sweep.Pinned.mismatch(in: "\(work)/scratch/checkouts", at: heads, mirrors: pinned.directory) == nil)
            try pinned.unpin(root)
            #expect(!File.System.Stat.exists(at: File.Path("\(root)/Tests/\(Rule.Application.Sweep.Pinned.file)")))
        }
    }

    extension `Rule.Application.Sweep.Pinned Tests` {
        static func manifest(_ name: Swift.String, target: Swift.String, dependency: Swift.String = "") -> Swift.String {
            let taken = dependency.isEmpty ? "" : ".product(name: \"Leaf\", package: \"leaf\")"
            return """
                // swift-tools-version: 6.4
                import PackageDescription

                let package = Package(
                    name: "\(name)",
                    products: [.library(name: "\(target)", targets: ["\(target)"])],
                    dependencies: [\(dependency)],
                    targets: [.target(name: "\(target)", dependencies: [\(taken)])]
                )

                """
        }

        static func run(_ command: [Swift.String], in directory: Swift.String) async throws -> Swift.String {
            let ran = try await Rule.Application.Sweep.step(command, in: directory, until: Swift.ContinuousClock.now.advanced(by: .seconds(120)))
            try #require(ran.code == 0, "\(command.joined(separator: " ")): \(ran.err)")
            return Swift.String(ran.out.filter { !$0.isWhitespace })
        }

        static func commit(in directory: Swift.String) async throws -> Swift.String {
            _ = try await Self.run(["git", "add", "."], in: directory)
            _ = try await Self.run(
                ["git", "-c", "user.name=t", "-c", "user.email=t@example.invalid", "-c", "commit.gpgsign=false", "commit", "--quiet", "-m", "c"],
                in: directory
            )
            return try await Self.run(["git", "rev-parse", "HEAD"], in: directory)
        }
    }
#endif
