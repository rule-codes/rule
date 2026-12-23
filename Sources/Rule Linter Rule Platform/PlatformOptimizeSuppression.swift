#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `optimize suppression attribute` = Lint.Rule(.`optimize suppression attribute`, suppression: .next) { source in
            PlatformOptimizeSuppression.found(in: source.tree)
        }
    }

    internal func platformOptimizeSuppressionSemanticsString(
        _ node: AttributeSyntax
    ) -> Swift::String? {
        guard case .argumentList(let arguments)? = node.arguments,
            let first = arguments.first,
            let literal = first.expression.as(StringLiteralExprSyntax.self)
        else { return nil }
        var value = ""
        for segment in literal.segments {
            guard let simple = segment.as(StringSegmentSyntax.self) else { return nil }
            value += simple.content.text
        }
        return value
    }

    internal enum PlatformOptimizeSuppression {}

    extension PlatformOptimizeSuppression {
        internal static func found(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
            var matches: [Lint.Rule.Site] = []
            Lint.Syntax.walk(in: tree) { node in
                guard let node = node.as(AttributeSyntax.self) else { return .visitChildren }
                let name = node.attributeName.trimmedDescription
                if name == "_optimize" {
                    if let arguments = node.arguments {
                        let mode = arguments.trimmedDescription
                        if mode == "none" || mode == "size" {
                            matches.append(Lint.Rule.Site(node))
                        }
                    }
                } else if name == "_semantics" {
                    if let value = platformOptimizeSuppressionSemanticsString(node),
                        value.hasPrefix("optimize.no.")
                    {
                        matches.append(Lint.Rule.Site(node))
                    }
                }
                return .visitChildren
            }
            return matches
        }

    }
#endif
