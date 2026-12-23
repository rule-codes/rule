#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `lifecycle typealias review` = Lint.Rule(.`lifecycle typealias review`, default: .note) { source in
            Lint.Syntax.collect(
                TypeAliasDeclSyntax.self,
                in: source.tree,
                where: { node in
                    node.name.text == "Error"
                        && lifecycleIsLifecycleErrorMemberType(node.initializer.value)
                }
            )
            .map { Lint.Rule.Site($0.name) }
        }
    }

    private func lifecycleIsLifecycleErrorMemberType(_ type: TypeSyntax) -> Swift::Bool {
        guard let member = type.as(MemberTypeSyntax.self) else { return false }
        guard member.name.text == "Error" else { return false }
        guard let parent = member.baseType.as(MemberTypeSyntax.self) else {
            if let base = member.baseType.as(IdentifierTypeSyntax.self),
                base.name.text == "Lifecycle"
            {
                return true
            }
            return false
        }
        return parent.name.text == "Lifecycle"
    }
#endif
