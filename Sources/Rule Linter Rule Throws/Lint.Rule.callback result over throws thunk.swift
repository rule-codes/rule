#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `callback result over throws thunk` = Lint.Rule(.`callback result over throws thunk`) { source in
            Lint.Syntax.collect(FunctionTypeSyntax.self, in: source.tree)
                .flatMap { node in
                    node.parameters.compactMap { resultCallbackTokenPosition(in: $0.type) }
                }
                .map { Lint.Rule.Site(at: $0) }
        }
    }

    private func resultCallbackTokenPosition(in type: TypeSyntax) -> AbsolutePosition? {
        var current = type
        while let optional = current.as(OptionalTypeSyntax.self) { current = optional.wrappedType }
        while let iuo = current.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
            current = iuo.wrappedType
        }
        while let attributed = current.as(AttributedTypeSyntax.self) { current = attributed.baseType }
        if let identifier = current.as(IdentifierTypeSyntax.self),
            identifier.name.text == "Result",
            identifier.genericArgumentClause?.arguments.count == 2
        {
            return identifier.name.positionAfterSkippingLeadingTrivia
        }
        if let member = current.as(MemberTypeSyntax.self),
            member.name.text == "Result",
            member.genericArgumentClause?.arguments.count == 2,
            let base = member.baseType.as(IdentifierTypeSyntax.self),
            base.name.text == "Swift"
        {
            return member.name.positionAfterSkippingLeadingTrivia
        }
        if let array = current.as(ArrayTypeSyntax.self) {
            return resultCallbackTokenPosition(in: array.element)
        }
        if let tuple = current.as(TupleTypeSyntax.self) {
            for element in tuple.elements {
                if let position = resultCallbackTokenPosition(in: element.type) { return position }
            }
            return nil
        }
        if let dictionary = current.as(DictionaryTypeSyntax.self) {
            return resultCallbackTokenPosition(in: dictionary.value)
        }
        return nil
    }
#endif
