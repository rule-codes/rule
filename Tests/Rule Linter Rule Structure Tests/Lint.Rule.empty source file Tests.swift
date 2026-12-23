#if Command
    import Foundation
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import Testing

    @testable import Rule_Linter_Rule_Structure

    extension `Lint.Rule Tests` {
        @Suite
        struct `empty source file Tests` {
            @Suite struct Unit {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`empty source file Tests` {
        static func parsed(_ source: Swift::String, file: Swift::String = "Sources/X/exports.swift") -> Lint.Source.Parsed {
            Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
        }
    }

    extension `Lint.Rule Tests`.`empty source file Tests`.Unit {
        @Test
        func `a file of white space is flagged and a file of code is not`() {
            let rule = Lint.Rule.`empty source file`
            #expect(rule.observe(`Lint.Rule Tests`.`empty source file Tests`.parsed(""), .warning).findings.count == 1)
            #expect(rule.observe(`Lint.Rule Tests`.`empty source file Tests`.parsed("\n \t\n"), .warning).findings.count == 1)
            #expect(rule.observe(`Lint.Rule Tests`.`empty source file Tests`.parsed("import X\n"), .warning).findings.isEmpty)
            #expect(rule.observe(`Lint.Rule Tests`.`empty source file Tests`.parsed("// note\n"), .warning).findings.isEmpty)
            #expect(
                rule.observe(`Lint.Rule Tests`.`empty source file Tests`.parsed("", file: "Package.swift"), .warning)
                    .findings.isEmpty
            )
        }
    }

    extension `Lint.Rule Tests`.`empty source file Tests` {
        static func repair(manifest: Swift::String, files: [Swift::String: Swift::String]) throws -> Lint.Rule.Repair.Proposal {
            let file = "Sources/X/exports.swift"
            let root = FileManager.default.temporaryDirectory
                .appendingPathComponent("empty-source-\(UUID().uuidString)").path
            defer { try? FileManager.default.removeItem(atPath: root) }
            for (path, text) in files.merging(["Package.swift": manifest, file: "\n"], uniquingKeysWith: { $1 }) {
                let url = URL(fileURLWithPath: root + "/" + path)
                try FileManager.default.createDirectory(
                    at: url.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try Data(text.utf8).write(to: url)
            }
            let control = Lint.Rule.Control(
                id: "probe",
                source: "\n",
                path: Path::Path(stringLiteral: file),
                expectation: .clean,
                files: Dictionary(uniqueKeysWithValues: files.map { (Path::Path(stringLiteral: $0.key), $0.value) })
            )
            let index = control.index(tree: Parser.parse(source: "\n")) { Parser.parse(source: $0) }
            let parsed = Lint.Source.parsed(
                from: "\n",
                file: Lint.Source.Name(root + "/" + file),
                path: Path::Path(stringLiteral: file),
                index: index
            )
            return Lint.Rule.`empty source file`.repair(parsed)
        }
    }

    extension `Lint.Rule Tests`.`empty source file Tests`.Integration {
        @Test
        func `repair deletes an empty file and keeps a file of code`() throws {
            let manifest = "// swift-tools-version: 6.2\nimport PackageDescription\n"
            let proposal = try `Lint.Rule Tests`.`empty source file Tests`.repair(
                manifest: manifest,
                files: ["Sources/X/Value.swift": "let x = 1\n"]
            )
            #expect(proposal == .edits([.delete(path: "Sources/X/exports.swift")]))
            #expect(rule.repair(`Lint.Rule Tests`.`empty source file Tests`.parsed("let x = 1\n")) == .unchanged)
        }

        @Test
        func `repair keeps the only source of a target`() throws {
            let manifest = "// swift-tools-version: 6.2\nimport PackageDescription\n"
            let proposal = try `Lint.Rule Tests`.`empty source file Tests`.repair(
                manifest: manifest,
                files: ["Sources/Y/Value.swift": "let x = 1\n"]
            )
            #expect(proposal == .unchanged)
        }

        @Test
        func `repair keeps a file the manifest names in sources`() throws {
            let manifest = """
                // swift-tools-version: 6.2
                import PackageDescription
                let package = Package(name: "X", targets: [.target(name: "X", sources: ["exports.swift", "Value.swift"])])
                """
            let proposal = try `Lint.Rule Tests`.`empty source file Tests`.repair(
                manifest: manifest,
                files: ["Sources/X/Value.swift": "let x = 1\n"]
            )
            #expect(proposal == .unchanged)
        }

        var rule: Lint.Rule { .`empty source file` }
    }
#endif
