#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `unknown default` = Lint.Rule(.`unknown default`) { source in
            let caseNames = Swift::Set(Lint.Syntax.collect(EnumCaseElementSyntax.self, in: source.tree).map(\.name.text))
            return Lint.Syntax.collect(SwitchCaseSyntax.self, in: source.tree).compactMap { node in
                guard let attribute = node.attribute,
                    attribute.attributeName.trimmedDescription == "unknown",
                    idiomIsDefaultLikeLabel(node.label),
                    idiomSwitchesOverLocalEnum(node, caseNames: caseNames)
                else { return nil }
                return Lint.Rule.Site(attribute)
            }
        }
    }

    private func idiomIsWildcard(_ pattern: PatternSyntax) -> Swift::Bool {
        if pattern.is(WildcardPatternSyntax.self) { return true }
        if let expressionPattern = pattern.as(ExpressionPatternSyntax.self) {
            return expressionPattern.expression.is(DiscardAssignmentExprSyntax.self)
        }
        return false
    }

    private func idiomIsDefaultLikeLabel(_ label: SwitchCaseSyntax.Label) -> Swift::Bool {
        if case .default = label { return true }
        if case .case(let caseLabel) = label {
            return caseLabel.caseItems.allSatisfy { idiomIsWildcard($0.pattern) }
        }
        return false
    }

    private func idiomSwitchesOverLocalEnum(_ node: SwitchCaseSyntax, caseNames: Swift::Set<Swift::String>) -> Swift::Bool {
        guard let cases = node.parent?.as(SwitchCaseListSyntax.self) else { return false }
        var named: [Swift::String] = []
        for element in cases {
            guard case .switchCase(let switchCase) = element,
                case .case(let label) = switchCase.label
            else { continue }
            for item in label.caseItems {
                for token in item.pattern.tokens(viewMode: .sourceAccurate) {
                    if token.tokenKind == .period, let next = token.nextToken(viewMode: .sourceAccurate),
                        case .identifier(let name) = next.tokenKind
                    {
                        named.append(name)
                    }
                }
            }
        }
        return !named.isEmpty && named.allSatisfy(caseNames.contains)
    }
#endif
