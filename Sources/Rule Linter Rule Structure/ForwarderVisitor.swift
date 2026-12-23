#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let forwarder = Lint.Rule(.`forwarder`) { source in
            ForwarderVisitor().matches(in: source.tree)
        }
    }

    internal struct ForwarderVisitor {}

    extension ForwarderVisitor {

        func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            var matches: [Lint.Rule.Site] = []
            Lint.Syntax.walk(in: tree) { node in
                guard let attribute = node.as(AttributeSyntax.self) else { return .visitChildren }
                if let match = match(attribute) { matches.append(match) }
                return .skipChildren
            }
            return matches
        }

        private func match(_ node: AttributeSyntax) -> Lint.Rule.Site? {
            guard node.attributeName.trimmedDescription == "available",
                case .availability(let arguments)? = node.arguments
            else { return nil }
            var deprecated = false
            var forwards = false
            for argument in arguments {
                switch argument.argument {
                case .token(let token):
                    if token.text == "deprecated" { deprecated = true }

                case .availabilityLabeledArgument(let labeled):
                    if labeled.label.text == "renamed" { forwards = true }
                    if labeled.label.text == "message",
                        labeled.value.trimmedDescription.hasPrefix("\"rewrite: ")
                    {
                        forwards = true
                    }

                default:
                    break
                }
            }
            guard deprecated, forwards else { return nil }
            return Lint.Rule.Site(node)
        }
    }
#endif
