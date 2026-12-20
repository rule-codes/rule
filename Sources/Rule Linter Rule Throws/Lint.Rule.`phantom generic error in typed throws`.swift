public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `phantom generic error in typed throws` = Lint.Rule(
        id: "phantom generic error in typed throws",
        default: .warning,
        controls: [
            .init(
                id: "phantom generic error declaration site",
                source: "public struct Parser<Input> { "
                    + "public enum Error: Swift.Error { case invalid } }",
                path: "Sources/Throws Consumer/PhantomErrorDeclaration.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "phantom generic error use site",
                source: "public struct Parser<Input> { "
                    + "public typealias Failure = Parser<Input>.Error }",
                path: "Sources/Throws Consumer/PhantomErrorUse.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "phantom generic error substantive parameter",
                source: "public struct Parser<Input> { "
                    + "public enum Error: Swift.Error { case invalid(Input) } }",
                path: "Sources/Throws Consumer/GenericErrorDeclaration.swift",
                expectation: .clean
            ),
            .init(
                id: "phantom generic error nongeneric owner",
                source: "public struct Parser { public enum Error: Swift.Error { case invalid } }",
                path: "Sources/Throws Consumer/NongenericErrorDeclaration.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            ThrowsPhantomGenericErrorVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            ).matches(in: source.tree)
        }
    )
}

@usableFromInline
internal let throwsPhantomGenericErrorMessage: Swift::String =
    "[phantom generic error in typed throws] [API-ERR-009]: error type is nested "
    + "in a generic type but never uses its parameter — an accidentally-generic "
    + "`@error` SIL result that can trip `FunctionSignatureOpts` under "
    + "`-O -enable-default-cmo` (`SILArgument.cpp:40`, swiftlang/swift#89617), "
    + "aborting release builds of this package AND of every consumer. Hoist the "
    + "enum to non-generic module scope (`__<Domain>Error`) and keep a "
    + "`public typealias Error` on the generic type so the old spelling still "
    + "resolves — behaviour-preserving, since the cases never used the parameter. "
    + "This shape is necessary but NOT sufficient for the crash (it also needs an "
    + "eliminable argument, which is invisible here): confirm with a release build "
    + "rather than assuming either way."

@usableFromInline
internal let throwsPhantomGenericErrorUseSiteMessage: Swift::String =
    "[phantom generic error in typed throws] [API-ERR-009]: typed-throws position "
    + "names an error type spelled with the enclosing type's generic arguments "
    + "(`Owner<Param>.Error`). If the error enum is NOT yet hoisted, this is the "
    + "`FunctionSignatureOpts` release-build ICE shape "
    + "(`SILArgument.cpp:40`, swiftlang/swift#89617): hoist the enum to non-generic "
    + "module scope and keep a `public typealias Error` for the old spelling. If it "
    + "IS already hoisted, the type is fine and only the spelling is stale — name "
    + "the hoisted type directly (`typealias Failure = __<Domain>Error`) so the "
    + "signature no longer reads as parameterised. Either way, confirm with a "
    + "release build rather than assuming: this shape is necessary but not "
    + "sufficient for the crash."

private let throwsPhantomGenericErrorNames: Set<Swift::String> = ["Error", "Failure"]

private func throwsPhantomLeafName(of type: TypeSyntax) -> Swift::String? {
    var current = type
    while let optional = current.as(OptionalTypeSyntax.self) { current = optional.wrappedType }
    while let attributed = current.as(AttributedTypeSyntax.self) { current = attributed.baseType }
    if let member = current.as(MemberTypeSyntax.self) { return member.name.text }
    if let identifier = current.as(IdentifierTypeSyntax.self) { return identifier.name.text }
    return nil
}

private func throwsPhantomBaseGenericArguments(_ type: TypeSyntax) -> [Swift::String] {
    var current = type
    while let optional = current.as(OptionalTypeSyntax.self) { current = optional.wrappedType }
    while let attributed = current.as(AttributedTypeSyntax.self) { current = attributed.baseType }
    guard let member = current.as(MemberTypeSyntax.self) else { return [] }
    var base = member.baseType
    while true {
        if let identifier = base.as(IdentifierTypeSyntax.self) {
            return identifier.genericArgumentClause?.arguments.map {
                $0.argument.trimmedDescription
            }
                ?? []
        }
        if let inner = base.as(MemberTypeSyntax.self) {
            if let clause = inner.genericArgumentClause {
                return clause.arguments.map { $0.argument.trimmedDescription }
            }
            base = inner.baseType
            continue
        }
        return []
    }
}

private func throwsPhantomArgumentsAreInScopeParameters(
    _ arguments: [Swift::String],
    inScope: Set<Swift::String>
) -> Swift::Bool {
    for argument in arguments where inScope.contains(argument) { return true }
    return false
}

private func throwsPhantomDedupKey(_ owner: Swift::String) -> Swift::String {
    let withoutGenerics = owner.prefix { $0 != "<" }
    let leaf = withoutGenerics.split(separator: ".").last.map(Swift::String.init)
    return leaf ?? Swift::String(withoutGenerics)
}

internal func throwsPhantomGenericParameterNames(
    _ clause: GenericParameterClauseSyntax?
) -> [Swift::String] {
    guard let clause else { return [] }
    return clause.parameters.map { $0.name.text }
}

private func throwsPhantomUsesParameterSubstantively(
    _ members: MemberBlockItemListSyntax,
    parameter: Swift::String
) -> Swift::Bool {
    members.contains { member in
        Lint.Syntax.contains(
            IdentifierTypeSyntax.self,
            in: member,
            skipping: { $0.is(GenericArgumentClauseSyntax.self) },
            where: { $0.name.text == parameter }
        )
    }
}

internal struct ThrowsPhantomGenericErrorVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
}

extension ThrowsPhantomGenericErrorVisitor {

    private struct Site {
        let position: AbsolutePosition
        let owner: Swift::String
        let message: Swift::String
    }

    func matches(in tree: some SyntaxProtocol) -> [Diagnostic.Record] {
        let fileGenerics: [Swift::String: [Swift::String]] =
            if tree.is(SourceFileSyntax.self) { throwsPhantomFileGenerics(in: tree) } else { [:] }
        var reported: Set<Swift::String> = []
        var matches: [Diagnostic.Record] = []
        for node in Lint.Syntax.collect(Syntax.self, in: tree) {
            guard let site = site(at: node, fileGenerics: fileGenerics),
                reported.insert(throwsPhantomDedupKey(site.owner)).inserted
            else { continue }
            matches.append(record(site))
        }
        return matches
    }

    private func site(
        at node: Syntax,
        fileGenerics: [Swift::String: [Swift::String]]
    ) -> Site? {
        if let declaration = node.as(EnumDeclSyntax.self) {
            return declarationSite(declaration, fileGenerics: fileGenerics)
        }
        if let alias = node.as(TypeAliasDeclSyntax.self) {
            guard alias.name.text == "Failure" else { return nil }
            return checkUseSite(alias.initializer.value, fileGenerics: fileGenerics)
        }
        if let clause = node.as(ThrowsClauseSyntax.self), let type = clause.type {
            return checkUseSite(type, fileGenerics: fileGenerics)
        }
        return nil
    }

    private func declarationSite(
        _ node: EnumDeclSyntax,
        fileGenerics: [Swift::String: [Swift::String]]
    ) -> Site? {
        guard throwsPhantomGenericErrorNames.contains(node.name.text) else { return nil }
        guard throwsPhantomGenericParameterNames(node.genericParameterClause).isEmpty else {
            return nil
        }
        guard hasCases(node.memberBlock.members) else { return nil }

        let (owner, parameters) = enclosingGenericScope(Syntax(node), fileGenerics: fileGenerics)
        guard let owner, !parameters.isEmpty else { return nil }
        for parameter in parameters
        where throwsPhantomUsesParameterSubstantively(
            node.memberBlock.members,
            parameter: parameter
        ) {
            return nil
        }
        return Site(
            position: node.name.positionAfterSkippingLeadingTrivia,
            owner: owner,
            message: throwsPhantomGenericErrorMessage
        )
    }

    private func checkUseSite(
        _ type: TypeSyntax,
        fileGenerics: [Swift::String: [Swift::String]]
    ) -> Site? {
        guard let leaf = throwsPhantomLeafName(of: type),
            throwsPhantomGenericErrorNames.contains(leaf)
        else { return nil }
        let arguments = throwsPhantomBaseGenericArguments(type)
        guard !arguments.isEmpty else { return nil }
        let inScope = inScopeParameters(Syntax(type), fileGenerics: fileGenerics)
        guard throwsPhantomArgumentsAreInScopeParameters(arguments, inScope: inScope) else {
            return nil
        }
        guard let member = type.as(MemberTypeSyntax.self) else { return nil }
        return Site(
            position: type.positionAfterSkippingLeadingTrivia,
            owner: member.baseType.trimmedDescription,
            message: throwsPhantomGenericErrorUseSiteMessage
        )
    }

    private func hasCases(_ members: MemberBlockItemListSyntax) -> Swift::Bool {
        for member in members where member.decl.is(EnumCaseDeclSyntax.self) { return true }
        return false
    }

    private func enclosingGenericScope(
        _ node: Syntax,
        fileGenerics: [Swift::String: [Swift::String]]
    ) -> (Swift::String?, [Swift::String]) {
        var current = node.parent
        while let parent = current {
            if let decl = parent.as(StructDeclSyntax.self) {
                let parameters = throwsPhantomGenericParameterNames(decl.genericParameterClause)
                if !parameters.isEmpty { return (decl.name.text, parameters) }
            }
            if let decl = parent.as(EnumDeclSyntax.self) {
                let parameters = throwsPhantomGenericParameterNames(decl.genericParameterClause)
                if !parameters.isEmpty { return (decl.name.text, parameters) }
            }
            if let decl = parent.as(ClassDeclSyntax.self) {
                let parameters = throwsPhantomGenericParameterNames(decl.genericParameterClause)
                if !parameters.isEmpty { return (decl.name.text, parameters) }
            }
            if let decl = parent.as(ActorDeclSyntax.self) {
                let parameters = throwsPhantomGenericParameterNames(decl.genericParameterClause)
                if !parameters.isEmpty { return (decl.name.text, parameters) }
            }
            if let ext = parent.as(ExtensionDeclSyntax.self) {
                let path = ext.extendedType.trimmedDescription
                let leaf = path.split(separator: ".").last.map(Swift::String.init) ?? path
                if let parameters = fileGenerics[leaf], !parameters.isEmpty {
                    return (path, parameters)
                }
            }
            current = parent.parent
        }
        return (nil, [])
    }

    private func inScopeParameters(
        _ node: Syntax,
        fileGenerics: [Swift::String: [Swift::String]]
    ) -> Set<Swift::String> {
        var names: Set<Swift::String> = []
        var current = node.parent
        while let parent = current {
            if let decl = parent.as(StructDeclSyntax.self) {
                names.formUnion(throwsPhantomGenericParameterNames(decl.genericParameterClause))
            }
            if let decl = parent.as(EnumDeclSyntax.self) {
                names.formUnion(throwsPhantomGenericParameterNames(decl.genericParameterClause))
            }
            if let decl = parent.as(ClassDeclSyntax.self) {
                names.formUnion(throwsPhantomGenericParameterNames(decl.genericParameterClause))
            }
            if let decl = parent.as(ActorDeclSyntax.self) {
                names.formUnion(throwsPhantomGenericParameterNames(decl.genericParameterClause))
            }
            if let decl = parent.as(FunctionDeclSyntax.self) {
                names.formUnion(throwsPhantomGenericParameterNames(decl.genericParameterClause))
            }
            if let ext = parent.as(ExtensionDeclSyntax.self) {
                let path = ext.extendedType.trimmedDescription
                let leaf = path.split(separator: ".").last.map(Swift::String.init) ?? path
                if let parameters = fileGenerics[leaf] { names.formUnion(parameters) }
            }
            current = parent.parent
        }
        return names
    }

    private func record(_ site: Site) -> Diagnostic.Record {
        let location = converter.location(for: site.position)
        return Diagnostic.Record(
            location: Source.Location(
                fileID: source.name.id,
                filePath: source.name.path,
                line: Text.Line.Number(UInt(location.line)),
                column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
            ),
            severity: severity,
            identifier: "phantom generic error in typed throws",
            message: site.message
        )
    }
}
