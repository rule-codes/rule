public import Lint
internal import Linter_Rule_Scope
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `testable import` = Lint.Rule(
        id: "testable import",
        default: .note,
        controls: [
            .init(
                id: "testable import of a module",
                source: "@testable import Fixture\n@_spi(Internals) import Other",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "testable import public interface only",
                source: "import Fixture\nimport Testing",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard Manifest.Test(source) != nil else { return [] }
            return Lint.Syntax.collect(ImportDeclSyntax.self, in: source.tree).compactMap { node in
                let written = node.attributes.compactMap { element -> Swift::String? in
                    guard case .attribute(let attribute) = element else { return nil }
                    return attribute.attributeName.trimmedDescription
                }
                guard let attribute = ["testable", "_spi"].first(where: written.contains) else { return nil }
                return source.record(
                    at: node,
                    severity: severity,
                    identifier: "testable import",
                    message: "[testable import]: `@\(attribute) import \(node.path.trimmedDescription)` reaches past the "
                        + "public interface. A test calls what a user can call; internal code that no public call "
                        + "reaches is dead. Import the module plainly."
                )
            }
        }
    )
}
