public import Lint
internal import Lint_Rule_Scope
internal import Rule
internal import Rule_Definitions
internal import SwiftSyntax

extension Lint.Rule {
    public static let `raw concept` = Lint.Rule(
        .`raw concept`,
        suppression: .both
    ) { source in
        guard !Rule::Rule.Concept.isLeaf(source.file.name.id) else { return [] }
        var sites: [(node: Syntax, name: Swift::String, type: TypeSyntax, others: [Swift::String])] = []
        Lint.Syntax.walk(in: source.tree) { node in
            if let function = node.as(FunctionDeclSyntax.self) {
                sites += rawConceptParameters(function.signature.parameterClause)
            } else if let initializer = node.as(InitializerDeclSyntax.self) {
                sites += rawConceptParameters(initializer.signature.parameterClause)
            } else if let variable = node.as(VariableDeclSyntax.self), variable.parent?.is(MemberBlockItemSyntax.self) == true {
                for binding in variable.bindings {
                    guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                        let type = binding.typeAnnotation?.type
                    else { continue }
                    sites.append((Syntax(binding), name, type, []))
                }
            }
            return .visitChildren
        }
        let interfaces = Swift::Set(
            sites.filter { $0.name == "path" && $0.others.contains("module") }.map { rawConceptDeclaration(around: $0.node) }
        )
        return sites.compactMap { site in
            let declaration = rawConceptDeclaration(around: site.node)
            guard !Rule::Rule.Concept.text.contains("\(declaration).\(site.name)") else { return nil }
            let owner = rawConceptOwner(name: site.name, type: site.type, in: declaration, besideModule: interfaces.contains(declaration))
            return owner.map { owner in
                Lint.Rule.Site(site.node, case: "raw value", ["name": site.name, "owner": owner])
            }
        }
    }
}

private func rawConceptParameters(
    _ clause: FunctionParameterClauseSyntax
) -> [(node: Syntax, name: Swift::String, type: TypeSyntax, others: [Swift::String])] {
    let names = clause.parameters.map { ($0.secondName ?? $0.firstName).text }
    return zip(clause.parameters, names).compactMap { parameter, name in
        guard parameter.defaultValue?.value.is(MacroExpansionExprSyntax.self) != true else { return nil }
        return (Syntax(parameter), name, parameter.type, names)
    }
}

private func rawConceptDeclaration(around node: Syntax) -> Swift::String {
    var names: [Swift::String] = []
    var current = node.parent
    while let node = current {
        if let decl = node.as(ExtensionDeclSyntax.self) {
            names.append(decl.extendedType.trimmedDescription)
        } else if let decl = node.as(StructDeclSyntax.self) {
            names.append(decl.name.text)
        } else if let decl = node.as(ClassDeclSyntax.self) {
            names.append(decl.name.text)
        } else if let decl = node.as(EnumDeclSyntax.self) {
            names.append(decl.name.text)
        } else if let decl = node.as(ActorDeclSyntax.self) {
            names.append(decl.name.text)
        }
        current = node.parent
    }
    return names.reversed().joined(separator: ".")
}

private func rawConceptOwner(
    name: Swift::String,
    type: TypeSyntax,
    in declaration: Swift::String,
    besideModule: Swift::Bool
) -> Swift::String? {
    if rawConceptIsRaw(type) {
        if Rule::Rule.Concept.isNamePath(name, isList: rawConceptIsList(type), in: declaration, besideModule: besideModule) { return nil }
        let owner = Rule::Rule.Concept.owner(of: name)
        if owner == Rule::Rule.Concept.values["language"], Rule::Rule.Concept.isCodeBlock(declaration) { return nil }
        return owner
    }
    if rawConceptIsNumber(type) { return Rule::Rule.Concept.owner(of: name, in: Rule::Rule.Concept.numbers) }
    return nil
}

private func rawConceptIsNumber(_ type: TypeSyntax) -> Swift::Bool {
    if let optional = type.as(OptionalTypeSyntax.self) { return rawConceptIsNumber(optional.wrappedType) }
    return ["Int", "Swift.Int", "Swift::Int", "Int32", "Swift.Int32", "Swift::Int32", "UInt16", "Swift.UInt16", "Swift::UInt16"]
        .contains(type.trimmedDescription)
}

private func rawConceptIsList(_ type: TypeSyntax) -> Swift::Bool {
    if let optional = type.as(OptionalTypeSyntax.self) { return rawConceptIsList(optional.wrappedType) }
    return type.is(ArrayTypeSyntax.self)
}

private func rawConceptIsRaw(_ type: TypeSyntax) -> Swift::Bool {
    if let optional = type.as(OptionalTypeSyntax.self) { return rawConceptIsRaw(optional.wrappedType) }
    if let array = type.as(ArrayTypeSyntax.self) { return rawConceptIsRaw(array.element) }
    return ["String", "Swift.String", "Swift::String", "Substring", "Swift.Substring"].contains(type.trimmedDescription)
}
