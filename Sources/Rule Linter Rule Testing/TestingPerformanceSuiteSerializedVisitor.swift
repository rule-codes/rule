public import Lint
internal import Lint_Rule_Scope
internal import Rule_Definitions
internal import SwiftSyntax

extension Lint.Rule {
    public static let `performance suite serialized` = Lint.Rule(.`performance suite serialized`) { source in
        TestingPerformanceSuiteSerializedVisitor().matches(in: source.tree)
    }
}

internal struct TestingPerformanceSuiteSerializedVisitor {}

extension TestingPerformanceSuiteSerializedVisitor {

    func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
        Lint.Syntax.collect(Syntax.self, in: tree).compactMap { node in
            guard
                node.is(StructDeclSyntax.self) || node.is(EnumDeclSyntax.self) || node.is(ClassDeclSyntax.self)
                    || node.is(ActorDeclSyntax.self),
                let group = node.asProtocol((any DeclGroupSyntax).self),
                let name = node.asProtocol((any NamedDeclSyntax).self)?.name
            else { return nil }
            return check(name: name, attributes: group.attributes, members: group.memberBlock.members)
        }
    }

    private func suiteAttribute(_ attributes: AttributeListSyntax) -> AttributeSyntax? {
        for attribute in attributes {
            guard let attr = attribute.as(AttributeSyntax.self) else { continue }
            if attr.attributeName.trimmedDescription == "Suite" { return attr }
        }
        return nil
    }

    private func mentionsSerialized(_ attribute: AttributeSyntax) -> Swift::Bool {
        guard case .argumentList(let arguments) = attribute.arguments else { return false }
        for argument in arguments {
            if let member = argument.expression.as(MemberAccessExprSyntax.self),
                member.declName.baseName.text == "serialized"
            {
                return true
            }
        }
        return false
    }

    private func hasTestFunction(_ members: MemberBlockItemListSyntax) -> Swift::Bool {
        for member in members {
            guard let function = member.decl.as(FunctionDeclSyntax.self) else { continue }
            for attribute in function.attributes {
                guard let attr = attribute.as(AttributeSyntax.self) else { continue }
                if attr.attributeName.trimmedDescription == "Test" { return true }
            }
        }
        return false
    }

    private func check(
        name: TokenSyntax,
        attributes: AttributeListSyntax,
        members: MemberBlockItemListSyntax
    ) -> Lint.Rule.Site? {
        guard name.text == "Performance" else { return nil }
        if let attribute = suiteAttribute(attributes) {
            guard !mentionsSerialized(attribute) else { return nil }
        } else {
            guard hasTestFunction(members) else { return nil }
        }
        return Lint.Rule.Site(name)
    }
}
