#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `int public parameter` = Lint.Rule(
            .`int public parameter`
        ) { source in
            if Lint.Brand.owned(Lint.Brand.vocabulary, in: source) { return [] }
            return namingIntParameterSites(in: source.tree)
        }
    }

    private let namingIntParameterWitnessLabels: Swift::Set<Swift::String> = [
        "integerLiteral", "rawValue", "exactly", "truncatingIfNeeded", "clamping", "bitPattern",
    ]

    private let namingIntParameterWitnessSignatures: Swift::Set<[Swift::String]> = [
        ["sign", "exponent", "significand"]
    ]

    private func namingIntParameterIsBareInt(_ type: TypeSyntax) -> Bool {
        var current = type
        while let optional = current.as(OptionalTypeSyntax.self) {
            current = optional.wrappedType
        }
        while let iuo = current.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
            current = iuo.wrappedType
        }
        while let attributed = current.as(AttributedTypeSyntax.self) {
            current = attributed.baseType
        }
        while let tuple = current.as(TupleTypeSyntax.self), tuple.elements.count == 1,
            let element = tuple.elements.first
        {
            current = element.type
        }
        if let identifier = current.as(IdentifierTypeSyntax.self) {
            return identifier.name.text == "Int"
        }
        if let member = current.as(MemberTypeSyntax.self) {
            if member.name.text == "Int",
                let baseIdentifier = member.baseType.as(IdentifierTypeSyntax.self),
                baseIdentifier.name.text == "Swift"
            {
                return true
            }
        }
        return false
    }

    private func namingIntParameterSites(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
        var sites: [Lint.Rule.Site] = []

        func checkParameters(_ parameters: FunctionParameterListSyntax) {
            for parameter in parameters {
                guard namingIntParameterIsBareInt(parameter.type) else { continue }
                if let macro = parameter.defaultValue?.value.as(MacroExpansionExprSyntax.self),
                    ["line", "column"].contains(macro.macroName.text)
                {
                    continue
                }
                sites.append(Lint.Rule.Site(parameter.firstName, case: "parameter"))
            }
        }

        Lint.Syntax.walk(in: tree) { node in
            if let function = node.as(FunctionDeclSyntax.self) {
                guard Lint.Visibility.isDeclared(minimum: .public, in: function.modifiers, orExtensionAround: node) else {
                    return .visitChildren
                }
                if Naming.Build.methods.contains(function.name.text), Naming.isInsideExtensionPattern(node) {
                    return .visitChildren
                }
                checkParameters(function.signature.parameterClause.parameters)
                if let returnClause = function.signature.returnClause, namingIntParameterIsBareInt(returnClause.type) {
                    sites.append(Lint.Rule.Site(returnClause.type, case: "return"))
                }
            } else if let initializer = node.as(InitializerDeclSyntax.self) {
                guard Lint.Visibility.isDeclared(minimum: .public, in: initializer.modifiers, orExtensionAround: node) else {
                    return .visitChildren
                }
                let parameters = initializer.signature.parameterClause.parameters
                if let first = parameters.first, namingIntParameterWitnessLabels.contains(first.firstName.text) {
                    return .visitChildren
                }
                if namingIntParameterWitnessSignatures.contains(parameters.map(\.firstName.text)) {
                    return .visitChildren
                }
                checkParameters(parameters)
            } else if let subscriptDecl = node.as(SubscriptDeclSyntax.self) {
                guard Lint.Visibility.isDeclared(minimum: .public, in: subscriptDecl.modifiers, orExtensionAround: node) else {
                    return .visitChildren
                }
                checkParameters(subscriptDecl.parameterClause.parameters)
                if namingIntParameterIsBareInt(subscriptDecl.returnClause.type) {
                    sites.append(Lint.Rule.Site(subscriptDecl.returnClause.type, case: "return"))
                }
            }
            return .visitChildren
        }
        return sites
    }
#endif
