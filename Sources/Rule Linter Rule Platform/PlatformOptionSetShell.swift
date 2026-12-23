#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `optionset shell pattern` = Lint.Rule(.`optionset shell pattern`) { source in
            PlatformOptionSetShell.found(in: source.tree)
        }
    }

    internal func platformOptionSetShellConformsToOptionSet(
        _ inheritanceClause: InheritanceClauseSyntax?
    ) -> Swift::Bool {
        guard let inheritanceClause else { return false }
        for inherited in inheritanceClause.inheritedTypes {
            if let identifier = inherited.type.as(IdentifierTypeSyntax.self),
                identifier.name.text == "OptionSet"
            {
                return true
            }
            if let member = inherited.type.as(MemberTypeSyntax.self),
                member.name.text == "OptionSet",
                let base = member.baseType.as(IdentifierTypeSyntax.self),
                base.name.text == "Swift"
            {
                return true
            }
        }
        return false
    }

    internal func platformOptionSetShellIsStaticDecl(_ modifiers: DeclModifierListSyntax) -> Swift::Bool {
        for modifier in modifiers {
            if case .keyword(.static) = modifier.name.tokenKind {
                return true
            }
        }
        return false
    }

    internal func platformOptionSetShellIsSelfRawValueInit(
        _ initializer: InitializerClauseSyntax?,
        typeName: Swift::String
    ) -> Swift::Bool {
        guard let initializer else { return false }
        guard let call = initializer.value.as(FunctionCallExprSyntax.self) else {
            return false
        }
        let hasRawValueLabel = call.arguments.contains { $0.label?.text == "rawValue" }
        guard hasRawValueLabel else { return false }
        if let callee = call.calledExpression.as(DeclReferenceExprSyntax.self) {
            return callee.baseName.text == "Self" || callee.baseName.text == typeName
        }
        if let member = call.calledExpression.as(MemberAccessExprSyntax.self),
            member.declName.baseName.text == "init"
        {
            guard let base = member.base else { return true }
            if let baseRef = base.as(DeclReferenceExprSyntax.self) {
                return baseRef.baseName.text == "Self" || baseRef.baseName.text == typeName
            }
            return false
        }
        return false
    }

    internal enum PlatformOptionSetShell {}

    extension PlatformOptionSetShell {
        internal static func found(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
            var matches: [Lint.Rule.Site] = []
            Lint.Syntax.walk(in: tree) { node in
                guard let node = node.as(StructDeclSyntax.self) else { return .visitChildren }
                guard platformOptionSetShellConformsToOptionSet(node.inheritanceClause) else {
                    return .visitChildren
                }
                let typeName = Lint.Syntax.Identifier.unescaped(node.name.text)
                for member in Lint.Syntax.Conditional.members(node.memberBlock) {
                    guard let variable = member.decl.as(VariableDeclSyntax.self) else { continue }
                    guard platformOptionSetShellIsStaticDecl(variable.modifiers) else {
                        continue
                    }
                    for binding in variable.bindings {
                        if platformOptionSetShellIsSelfRawValueInit(binding.initializer, typeName: typeName) {
                            matches.append(Lint.Rule.Site(variable.bindingSpecifier))
                            break
                        }
                    }
                }
                return .visitChildren
            }
            return matches
        }
    }
#endif
