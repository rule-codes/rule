#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `feature suite isolation` = Lint.Rule(.`feature suite isolation`) { source in
            featureSuiteIsolationFound(in: source.tree).map { found in
                Lint.Rule.Site(found.node, here: "`\(found.suite)` carries `\(found.text)`; take it off.")
            }
        }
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
#endif
