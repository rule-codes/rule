public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `unknown default` = Lint.Rule(
        id: "unknown default",
        default: .warning,
        controls: [
            .init(
                id: "unknown default annotated",
                source: "enum Value { case byte, other }\nfunc classify(value: Value) { switch value { case .byte: break; @unknown default: break } }",
                path: "Sources/Idiom Core/UnknownDefault.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unknown default over a foreign enum",
                source: "func classify(value: FloatingPointClassification) { switch value { case .signalingNaN: break; @unknown default: break } }",
                path: "Sources/Idiom Core/ForeignUnknownDefault.swift",
                expectation: .clean
            ),
            .init(
                id: "unknown default explicit cases",
                source: "func classify(value: Value) { switch value { case .byte: break; case .other: break } }",
                path: "Sources/Idiom Core/ExplicitCases.swift",
                expectation: .clean
            ),
            .init(
                id: "unknown default plain",
                source: "func classify(value: Value) { switch value { case .byte: break; default: break } }",
                path: "Sources/Idiom Core/PlainDefault.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let caseNames = Swift::Set(Lint.Syntax.collect(EnumCaseElementSyntax.self, in: source.tree).map(\.name.text))
            return Lint.Syntax.collect(SwitchCaseSyntax.self, in: source.tree).compactMap { node in
                guard let attribute = node.attribute,
                    attribute.attributeName.trimmedDescription == "unknown",
                    idiomIsDefaultLikeLabel(node.label),
                    idiomSwitchesOverLocalEnum(node, caseNames: caseNames)
                else { return nil }
                return source.record(
                    at: attribute,
                    severity: severity,
                    identifier: "unknown default",
                    message: idiomUnknownDefaultMessage
                )
            }
        }
    )
}

@usableFromInline
internal let idiomUnknownDefaultMessage: Swift::String =
    "[unknown default]: handle new enum cases explicitly instead of "
    + "adding `@unknown default` — the compile-time missed-case signal is "
    + "the asset, and `@unknown default` trades it for a runtime "
    + "fallthrough."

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
