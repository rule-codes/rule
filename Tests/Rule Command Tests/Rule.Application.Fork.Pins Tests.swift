#if Command
    import File_System
    import Git
    import Git_Client
    import Rule
    import Rule_Fork
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Fork.Pins {
        @Suite(.serialized, .timeLimit(.minutes(10))) struct Test {
            typealias Fork = Rule.Application.Fork
            typealias Repository = Fork.Oracle.Test

            @Test
            func `surface builds an original without its Package.resolved where that cannot be resolved`() async throws {
                let made = try Self.made(pinning: Self.unknown, original: "Lower.shared")
                defer { try? made.root.delete.recursive() }
                let checked = try await Fork.Surface(work: "\(made.root.path)/work", inventory: made.inventory).check(made.checkout)
                #expect(!checked.failed)
                #expect(checked.lines.isEmpty)
                #expect(Rule.CI.Command.text(atPath: "\(checked.work)/upstream/Package.resolved")?.contains(Self.unknown) != true)
            }

            @Test
            func `surface builds an original with the versions its author pinned where that works`() async throws {
                let made = try Self.made(pinning: nil, original: "Lower.first")
                defer { try? made.root.delete.recursive() }
                let checked = try await Fork.Surface(work: "\(made.root.path)/work", inventory: made.inventory).check(made.checkout)
                #expect(!checked.failed)
                #expect(checked.lines.isEmpty)
                #expect(try #require(Rule.CI.Command.text(atPath: "\(checked.work)/upstream/Package.resolved")).contains(#""1.0.0""#))
            }

            @Test
            func `surface builds an original with other versions where it does not compile with the pinned ones`() async throws {
                let made = try Self.made(pinning: nil, original: "Lower.second")
                defer { try? made.root.delete.recursive() }
                let checked = try await Fork.Surface(work: "\(made.root.path)/work", inventory: made.inventory).check(made.checkout)
                #expect(!checked.failed)
                #expect(checked.lines.isEmpty)
                #expect(try #require(Rule.CI.Command.text(atPath: "\(checked.work)/upstream/Package.resolved")).contains(#""1.1.0""#))
            }

            @Test(arguments: ["green", ""])
            func `the oracle sees that a test fails in an original whose Package.resolved cannot be resolved`(state: Swift.String) async throws {
                let made = try Self.made(pinning: Self.unknown, original: "Lower.shared")
                defer { try? made.root.delete.recursive() }
                let build = #"{"platform": "\#(Rule.Application.Compose.platformName)", "before": {"state": "\#(state)"}}"#
                let comparison = "\(made.root.path)/comparison.json"
                try Rule.Application.Compose.write(#"{"version": "1.0.0", "builds": [\#(build)]}"#, at: comparison)
                let oracle = Fork.Oracle(work: "\(made.root.path)/work", inventory: made.inventory, comparison: comparison)
                let checked = try await oracle.check(made.checkout)
                #expect(!checked.failed)
                #expect(checked.lines.isEmpty)
            }

            @Test
            func `eval builds the tests of an original whose Package.resolved cannot be resolved`() async throws {
                let made = try Self.made(pinning: Self.unknown, original: "Lower.shared")
                defer { try? made.root.delete.recursive() }
                let (subject, _) = try await Fork.subject(of: made.checkout, inventory: made.inventory)
                let clone = "\(made.root.path)/clone"
                try await Fork.Eval.Sides(work: "\(made.root.path)", name: "upstream").build(subject, at: clone, without: [], tests: ["Tests/M.Tests"])
                #expect(Rule.CI.Command.text(atPath: "\(clone)/Package.resolved")?.contains(Self.unknown) != true)
            }

            static let unknown = Swift.String(repeating: "1", count: 40)

            static func made(
                pinning revision: Swift.String?,
                original: Swift.String
            ) throws -> (root: File.Directory, checkout: Swift.String, inventory: Swift.String) {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-pins", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-pins-"))
                let (lower, upstream, checkout) = ("\(root.path)/lower", "\(root.path)/upstream", "\(root.path)/fork")
                try Rule.Application.Compose.make("\(lower)/Sources/Lower")
                try Rule.Application.Compose.write(Self.manifest("Lower"), at: "\(lower)/Package.swift")
                let source = "public enum Lower { public static let shared = false; public static let first = false }\n"
                try Rule.Application.Compose.write(source, at: "\(lower)/Sources/Lower/Lower.swift")
                for arguments in Repository.commits { try Repository.git(arguments, at: lower) }
                let first = try Git.Client().head(at: try Rule.Application.Compose.path(lower)).description
                try Rule.Application.Compose.write(source.replacing("first", with: "second"), at: "\(lower)/Sources/Lower/Lower.swift")
                for arguments in Repository.commits.dropFirst() { try Repository.git(arguments.map { $0 == "1.0.0" ? "1.1.0" : $0 }, at: lower) }

                let taken = #", dependencies: [.package(url: "file://\#(lower)", from: "1.0.0")]"#
                let tests = #", .testTarget(name: "M.Tests", dependencies: ["M"])"#
                for (side, value, manifest) in [
                    (upstream, original, Self.manifest("M", taking: taken, with: #", dependencies: [.product(name: "Lower", package: "lower")]"#, tests: tests)),
                    (checkout, "false", Self.manifest("M", tests: tests)),
                ] {
                    try Rule.Application.Compose.make("\(side)/Sources/M")
                    try Rule.Application.Compose.make("\(side)/Tests/M.Tests")
                    try Rule.Application.Compose.write(manifest, at: "\(side)/Package.swift")
                    let lead = side == upstream ? "import Lower\n" : ""
                    try Rule.Application.Compose.write("\(lead)public enum M { public static let shared = \(value) }\n", at: "\(side)/Sources/M/M.swift")
                    let test = "import Testing\nimport M\n@Test func value() { #expect(M.shared) }\n"
                    try Rule.Application.Compose.write(test, at: "\(side)/Tests/M.Tests/A.swift")
                }
                let pins = """
                    {
                      "pins" : [
                        {
                          "identity" : "lower",
                          "kind" : "remoteSourceControl",
                          "location" : "file://\(lower)",
                          "state" : { "revision" : "\(revision ?? first)", "version" : "1.0.0" }
                        }
                      ],
                      "version" : 3
                    }

                    """
                try Rule.Application.Compose.write(pins, at: "\(upstream)/Package.resolved")
                for side in [upstream, checkout] {
                    for arguments in Repository.commits { try Repository.git(arguments, at: side) }
                }
                return (root, checkout, try Self.stated(upstream, of: checkout, in: "\(root.path)"))
            }

            static func stated(_ upstream: Swift.String, of checkout: Swift.String, in root: Swift.String) throws -> Swift.String {
                try Repository.git(["remote", "add", "origin", "https://github.com/rule-forks/a-m"], at: checkout)
                let inventory = "\(root)/inventory.json"
                try Rule.Application.Compose.write(
                    #"{"placement": [{"repository": "rule-forks/a-m", "class": "fork", "upstream": "\#(upstream)", "matches": "1.0.0"}]}"#,
                    at: inventory
                )
                return inventory
            }

            static func manifest(
                _ name: Swift.String,
                taking dependencies: Swift.String = "",
                with products: Swift.String = "",
                tests: Swift.String = ""
            ) -> Swift.String {
                """
                // swift-tools-version: 6.0
                import PackageDescription

                let package = Package(name: "\(name.lowercased())", products: [.library(name: "\(name)", targets: ["\(name)"])]\(dependencies), \
                targets: [.target(name: "\(name)"\(products))\(tests)])

                """
            }
        }
    }
#endif
