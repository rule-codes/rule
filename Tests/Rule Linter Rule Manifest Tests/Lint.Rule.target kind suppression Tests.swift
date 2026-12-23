#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Linter
    import SwiftParser
    import SwiftSyntax
    import Testing
    import Text

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite struct `target kind suppression Tests` {
            static let rule = Lint.Rule.`target kind`

            static let manifest = """
                let package = Package(
                    name: "swift-owner",
                    products: [
                        .library(name: "Owner", targets: ["Owner"]),
                        // swift-linter:disable:next target kind
                        // REASON: the interposition needs a dynamic library in the process at launch.
                        .library(name: "Owner Interposition", type: .dynamic, targets: ["Owner"]),
                    ],
                    targets: [.target(name: "Owner")]
                )
                """

            static func suppression(_ source: Swift.String) -> Lint.Suppression {
                let tree = Parser.parse(source: source)
                return Lint.Suppression.scan(tree: tree, converter: SourceLocationConverter(fileName: "Package.swift", tree: tree))
            }

            @Test func `disable next with a reason in the manifest suppresses a dynamic library product`() {
                let observation = Self.rule.observe(Lint.Source.parsed(from: Self.manifest, file: "Package.swift"), .warning)
                #expect(observation.findings.count == 1)
                let line = observation.findings.first?.location.line ?? Text.Line.Number(1)
                #expect(line == Text.Line.Number(7))
                let suppression = Self.suppression(Self.manifest)
                #expect(suppression.suppresses(line: line, rule: Self.rule.id, sanctioned: Self.rule.suppression))
            }

            @Test func `disable line is not sanctioned`() {
                #expect(!Self.rule.suppression.sanctions(.line))
            }
        }
    }
#endif
