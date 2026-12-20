public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `feature suite isolation` = Lint.Rule(
        id: "feature suite isolation",
        default: .warning,
        controls: [
            .init(
                id: "feature suite isolation main actor and serialized",
                source: "import Testing\n@MainActor @Suite(.serialized) struct `Shelf Tests` {\n"
                    + "  @Test func `adds a book`() async {}\n}",
                path: "Tests/Census Feature Tests/Shelf Tests.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "feature suite isolation parallel",
                source: "import Testing\n@Suite struct `Shelf Tests` {\n  @Test func `adds a book`() async {}\n}",
                path: "Tests/Census Feature Tests/Shelf Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "feature suite isolation a view test in a leaf",
                source: "import Testing\n@MainActor @Suite struct `Shelf Tests` {}",
                path: "census-app/Tests/Census SwiftUI Tests/Shelf Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            let components = source.path.underlying.split(separator: "/").filter { $0 != "." }
            guard components.count >= 3, components[0] == "Tests", components[1].hasSuffix(" Feature Tests") else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            return Lint.Rule.Observation(
                findings: featureSuiteIsolationFound(in: source.tree).map { found in
                    Lint.Scope.record(
                        at: found.node,
                        in: source,
                        severity: severity,
                        identifier: "feature suite isolation",
                        message: "[feature suite isolation] [IS2]: a feature's tests run in parallel and off the main "
                            + "actor, as the feature does. `\(found.suite)` carries `\(found.text)`; take it off."
                    )
                },
                coverage: .measured
            )
        }
    )
}

private func featureSuiteIsolationFound(
    in tree: SourceFileSyntax
) -> [(node: Syntax, suite: Swift::String, text: Swift::String)] {
    var found: [(node: Syntax, suite: Swift::String, text: Swift::String)] = []
    Lint.Syntax.walk(in: tree) { node in
        if let node = node.as(StructDeclSyntax.self) {
            found += featureSuiteIsolationJudge(node.attributes, name: node.name.text)
        } else if let node = node.as(ClassDeclSyntax.self) {
            found += featureSuiteIsolationJudge(node.attributes, name: node.name.text)
        } else if let node = node.as(ExtensionDeclSyntax.self) {
            found += featureSuiteIsolationJudge(node.attributes, name: node.extendedType.trimmedDescription)
        }
        return .visitChildren
    }
    return found
}

private func featureSuiteIsolationJudge(
    _ attributes: AttributeListSyntax,
    name: Swift::String
) -> [(node: Syntax, suite: Swift::String, text: Swift::String)] {
    var found: [(node: Syntax, suite: Swift::String, text: Swift::String)] = []
    for element in attributes {
        guard let attribute = element.as(AttributeSyntax.self) else { continue }
        let attributeName = attribute.attributeName.trimmedDescription
        if attributeName == "MainActor" {
            found.append((Syntax(attribute), name, "@MainActor"))
        } else if attributeName == "Suite", attribute.arguments?.trimmedDescription.contains(".serialized") == true {
            found.append((Syntax(attribute), name, ".serialized"))
        }
    }
    return found
}
