#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `namespace adoption typealias` = Lint.Rule(.`namespace adoption typealias`, default: .note) { source in
            if source.file.name.id.split(separator: "/", omittingEmptySubsequences: true).dropLast().contains("Tests") {
                return []
            }
            return Lint.Syntax.collect(TypeAliasDeclSyntax.self, in: source.tree, where: namingIsNamespaceAdoption)
                .map { Lint.Rule.Site($0.typealiasKeyword) }
        }
    }

    private func namingQualifiedAliasTarget(
        _ type: TypeSyntax
    ) -> (leaf: Swift::String, arguments: GenericArgumentClauseSyntax?)? {
        if let member = type.as(MemberTypeSyntax.self) {
            return (member.name.text, member.genericArgumentClause)
        }
        if let identifier = type.as(IdentifierTypeSyntax.self), identifier.moduleSelector != nil {
            return (identifier.name.text, identifier.genericArgumentClause)
        }
        return nil
    }

    private func namingIsParameterizedAdoption(
        _ node: TypeAliasDeclSyntax,
        arguments: GenericArgumentClauseSyntax?
    ) -> Swift::Bool {
        guard let lhsParameters = node.genericParameterClause?.parameters,
            !lhsParameters.isEmpty
        else { return false }
        guard let rhsArguments = arguments?.arguments,
            !rhsArguments.isEmpty
        else { return false }

        var lhsParameterNames: Swift::Set<Swift::String> = []
        for parameter in lhsParameters { lhsParameterNames.insert(parameter.name.text) }

        var forwardsAParameter = false
        var bindsAnExtraArgument = false
        for argument in rhsArguments {
            if let identifier = argument.argument.as(IdentifierTypeSyntax.self),
                identifier.genericArgumentClause == nil,
                lhsParameterNames.contains(identifier.name.text)
            {
                forwardsAParameter = true
            } else {
                bindsAnExtraArgument = true
            }
        }
        return forwardsAParameter && bindsAnExtraArgument
    }

    private func namingIsNamespaceAdoption(_ node: TypeAliasDeclSyntax) -> Swift::Bool {
        guard let target = namingQualifiedAliasTarget(node.initializer.value), target.leaf == node.name.text else {
            return false
        }
        return !Naming.isInsideConformingContext(Syntax(node))
            && !namingIsParameterizedAdoption(node, arguments: target.arguments)
    }
#endif
