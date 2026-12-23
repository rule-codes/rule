#if Command
    import Foundation
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Linter_Rule_Product
    import Testing

    @Suite
    struct `Lint.Rule.area direction Tests` {}

    extension `Lint.Rule.area direction Tests` {
        static let manifest = """
            let areas = ["Party", "Offering", "Account", "Issue"]
            let package = Package(name: "census", targets: [.target(name: "Census")])
            """

        static func findings(
            _ source: Swift::String,
            at path: Swift::String,
            files: [Swift::String: Swift::String]
        ) throws -> [Diagnostic.Record] {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("area-direction-\(UUID().uuidString)").path
            defer { try? FileManager.default.removeItem(atPath: root) }
            for (relative, text) in files.merging([path: source], uniquingKeysWith: { $1 }) {
                let url = URL(fileURLWithPath: root + "/" + relative)
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data(text.utf8).write(to: url)
            }
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(root + "/" + path), path: Path::Path(stringLiteral: path))
            return Lint.Rule.`area direction`.observe(parsed, .warning).findings
        }

        @Test
        func `the areas are read from the manifest of the product`() throws {
            let findings = try Self.findings(
                "extension Census.Offering {\n    var party: Census.Party? { nil }\n    var issue: Census.Issue? { nil }\n}",
                at: "Sources/Census/Census.Offering.swift",
                files: ["Package.swift": Self.manifest]
            )
            #expect(findings.map(\.location.line) == [3])
            #expect(findings.first?.message.contains("before `Census.Issue`") == true)
        }

        @Test
        func `a leaf package takes the areas of the product it wraps`() throws {
            let findings = try Self.findings(
                "extension Census.Party {\n    func issue() -> Census.Issue.ID { .init() }\n}",
                at: "census-server/Sources/Census Server/Census.Party+Server.swift",
                files: ["Package.swift": Self.manifest, "census-server/Package.swift": ".package(path: \"..\")"]
            )
            #expect(findings.map(\.location.line) == [2])
        }

        @Test
        func `a product that declares no areas has no direction`() throws {
            let findings = try Self.findings(
                "extension Census.Party { var issue: Census.Issue? { nil } }",
                at: "Sources/Census/Census.Party.swift",
                files: ["Package.swift": "let package = Package(name: \"census\")"]
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `the controls hold`() {
            for outcome in Lint.Rule.`area direction`.outcomes() {
                #expect(outcome.holds, "\(outcome)")
            }
        }
    }
#endif
