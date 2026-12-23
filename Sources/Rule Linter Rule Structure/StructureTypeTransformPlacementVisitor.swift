#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `type transform placement` = Lint.Rule(.`type transform placement`) { source in
            StructureTypeTransformPlacementVisitor().matches(in: source.tree)
        }
    }

    internal let structureTypeTransformPlacementPrefixes: [Swift::String] = ["to", "as"]

    internal func structureTypeTransformPlacementTransformSuffix(of name: Swift::String) -> Swift::String? {
        for prefix in structureTypeTransformPlacementPrefixes {
            guard name.hasPrefix(prefix) else { continue }
            let suffix = String(name.dropFirst(prefix.count))
            guard let first = suffix.first, first.isUppercase else { continue }
            return suffix
        }
        return nil
    }

    internal func structureTypeTransformPlacementReturnTypeLeafName(_ type: TypeSyntax) -> Swift::String? {
        if let identifier = type.as(IdentifierTypeSyntax.self) {
            return identifier.name.text
        }
        if let member = type.as(MemberTypeSyntax.self) {
            return member.name.text
        }
        if let optional = type.as(OptionalTypeSyntax.self) {
            return structureTypeTransformPlacementReturnTypeLeafName(optional.wrappedType)
        }
        if let iuo = type.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
            return structureTypeTransformPlacementReturnTypeLeafName(iuo.wrappedType)
        }
        if let someOrAny = type.as(SomeOrAnyTypeSyntax.self) {
            return structureTypeTransformPlacementReturnTypeLeafName(someOrAny.constraint)
        }
        return nil
    }

    internal func structureTypeTransformPlacementHasStaticOrClassModifier(
        _ modifiers: DeclModifierListSyntax
    ) -> Swift::Bool {
        for modifier in modifiers {
            switch modifier.name.tokenKind {
            case .keyword(.static), .keyword(.class):
                return true

            default:
                continue
            }
        }
        return false
    }

    internal struct StructureTypeTransformPlacementVisitor {}

    extension StructureTypeTransformPlacementVisitor {

        func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(FunctionDeclSyntax.self, in: tree, skipping: { $0.is(ProtocolDeclSyntax.self) })
                .compactMap(match)
        }

        private func match(_ node: FunctionDeclSyntax) -> Lint.Rule.Site? {
            if structureTypeTransformPlacementHasStaticOrClassModifier(node.modifiers) {
                return nil
            }
            if ["asUnownedSerialExecutor", "asUnownedTaskExecutor"].contains(node.name.text) {
                return nil
            }
            let name = node.name.text
            guard let suffix = structureTypeTransformPlacementTransformSuffix(of: name) else {
                return nil
            }
            guard let returnType = node.signature.returnClause?.type else {
                return nil
            }
            guard let returnLeaf = structureTypeTransformPlacementReturnTypeLeafName(returnType) else {
                return nil
            }
            guard returnLeaf == suffix else { return nil }
            return Lint.Rule.Site(node.funcKeyword)
        }
    }
#endif
