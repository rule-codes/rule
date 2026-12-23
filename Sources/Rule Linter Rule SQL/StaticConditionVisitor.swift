#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `static condition` = Lint.Rule(.`static condition`) { source in
            StaticConditionVisitor.names(in: source.tree).map { Site($0) }
        }
    }

    internal enum StaticConditionVisitor {}

    extension StaticConditionVisitor {
        static func names(in tree: SourceFileSyntax) -> [TokenSyntax] {
            Lint.Syntax.collect(FunctionDeclSyntax.self, in: tree).compactMap { node in
                guard node.modifiers.contains(where: { $0.name.text == "static" }),
                    !node.signature.parameterClause.parameters.isEmpty,
                    let from = from(node.signature.returnClause?.type),
                    let owner = owner(of: Syntax(node)),
                    from == "Self" || from == owner
                else { return nil }
                return node.name
            }
        }

        private static func from(_ type: TypeSyntax?) -> Swift::String? {
            guard let member = type?.as(MemberTypeSyntax.self), member.name.text == "Where",
                let base = member.baseType.as(IdentifierTypeSyntax.self), base.name.text == "SQL",
                let arguments = member.genericArgumentClause?.arguments, arguments.count == 1
            else { return nil }
            return arguments.first?.argument.trimmedDescription
        }

        private static func owner(of node: Syntax) -> Swift::String? {
            var current = node.parent
            while let scope = current {
                if let declaration = scope.as(ExtensionDeclSyntax.self) { return declaration.extendedType.trimmedDescription }
                if let declaration = scope.as(StructDeclSyntax.self) { return declaration.name.text }
                if let declaration = scope.as(EnumDeclSyntax.self) { return declaration.name.text }
                current = scope.parent
            }
            return nil
        }
    }
#endif
