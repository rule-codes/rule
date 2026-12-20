public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `uint8 forwarder missing disfavored` = Lint.Rule(
        id: "uint8 forwarder missing disfavored",
        default: .error,
        controls: [
            .init(
                id: "uint8 forwarder missing disfavored Byte domain",
                source: "extension Array where Element == Byte { public func append(_ value: UInt8) {} }",
                path: "Sources/Byte Core/UInt8Forwarder.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "uint8 forwarder missing disfavored annotation",
                source: "extension Array where Element == Byte { @_disfavoredOverload public func append(_ value: UInt8) {} }",
                path: "Sources/Byte Core/DisfavoredUInt8Forwarder.swift",
                expectation: .clean
            ),
            .init(
                id: "uint8 forwarder missing disfavored outside Byte",
                source: "extension Array { public func appendRaw(_ value: UInt8) {} }",
                path: "Sources/Byte Core/UnconstrainedUInt8Forwarder.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            var positions: [AbsolutePosition] = []
            Lint.Syntax.walk(in: source.tree) { node in
                if let function = node.as(FunctionDeclSyntax.self) {
                    if byteEnclosingExtension(node).map(byteExtensionIsByteDomain) == true,
                        !byteFunctionHasDisfavoredOverload(function.attributes),
                        byteFunctionMentionsUInt8(function)
                    {
                        positions.append(function.funcKeyword.positionAfterSkippingLeadingTrivia)
                    }
                } else if let initializer = node.as(InitializerDeclSyntax.self) {
                    if byteEnclosingExtension(node).map(byteExtensionIsByteDomain) == true,
                        !byteFunctionHasDisfavoredOverload(initializer.attributes),
                        byteInitializerMentionsUInt8(initializer)
                    {
                        positions.append(initializer.initKeyword.positionAfterSkippingLeadingTrivia)
                    }
                }
                return .visitChildren
            }
            return positions.map { position in
                source.record(
                    at: position,
                    severity: severity,
                    identifier: "uint8 forwarder missing disfavored",
                    message: byteUInt8ForwarderMissingDisfavoredMessage
                )
            }
        }
    )
}

@usableFromInline
internal let byteUInt8ForwarderMissingDisfavoredMessage: Swift::String =
    "[uint8 forwarder missing disfavored] [API-BYTE-006]: function in a "
    + "byte-domain extension takes a `UInt8` parameter or returns "
    + "`[UInt8]` without `@_disfavoredOverload`. The primary path is "
    + "`Byte`-typed; the `UInt8` forwarder MUST carry "
    + "`@_disfavoredOverload` so the stdlib-interop bridge does not "
    + "compete with the Byte primary at overload resolution. Either add "
    + "`@_disfavoredOverload` or remove the UInt8-typed companion."

private let byteCollectionTypeNames: Swift::Set<Swift::String> = [
    "Array",
    "ContiguousArray",
    "ArraySlice",
    "RangeReplaceableCollection",
    "Collection",
    "Sequence",
]

private func byteExtensionIsByteDomain(_ node: ExtensionDeclSyntax) -> Swift::Bool {
    if byteTypeIsArrayOfByte(node.extendedType) {
        return true
    }
    if byteTypeIsStdlibCollectionWithByteElement(
        node.extendedType,
        whereClause: node.genericWhereClause
    ) {
        return true
    }
    return false
}

private func byteTypeIsArrayOfByte(_ type: TypeSyntax) -> Swift::Bool {
    if let arrayType = type.as(ArrayTypeSyntax.self) {
        return byteTypeIsByteToken(arrayType.element)
    }
    if let identifier = type.as(IdentifierTypeSyntax.self) {
        let leaf = Lint.Syntax.Identifier.unescaped(identifier.name.text)
        if byteCollectionTypeNames.contains(leaf),
            let genericArgs = identifier.genericArgumentClause
        {
            for arg in genericArgs.arguments {
                if let argType = arg.argument.as(TypeSyntax.self),
                    byteTypeIsByteToken(argType)
                {
                    return true
                }
            }
        }
        return false
    }
    return false
}

private func byteTypeIsStdlibCollectionWithByteElement(
    _ type: TypeSyntax,
    whereClause: GenericWhereClauseSyntax?
) -> Swift::Bool {
    guard let identifier = type.as(IdentifierTypeSyntax.self) else { return false }
    guard
        byteCollectionTypeNames.contains(Lint.Syntax.Identifier.unescaped(identifier.name.text))
    else {
        return false
    }
    guard let whereClause else { return false }
    for requirement in whereClause.requirements {
        if byteRequirementIsElementEqualsByte(requirement) {
            return true
        }
    }
    return false
}

private func byteTypeIsByteToken(_ type: TypeSyntax) -> Swift::Bool {
    if let identifier = type.as(IdentifierTypeSyntax.self) {
        return Lint.Syntax.Identifier.unescaped(identifier.name.text) == "Byte"
    }
    if let memberType = type.as(MemberTypeSyntax.self) {
        return Lint.Syntax.Identifier.unescaped(memberType.name.text) == "Byte"
    }
    return false
}

private func byteRequirementIsElementEqualsByte(
    _ requirement: GenericRequirementSyntax
)
    -> Swift::Bool
{
    guard let sameType = requirement.requirement.as(SameTypeRequirementSyntax.self) else {
        return false
    }
    let left = Lint.Syntax.Identifier.unescaped(sameType.leftType.trimmedDescription)
    let right = Lint.Syntax.Identifier.unescaped(sameType.rightType.trimmedDescription)
    func isElement(_ text: Swift::String) -> Swift::Bool {
        text == "Element" || text.hasSuffix(".Element")
    }
    func isByte(_ text: Swift::String) -> Swift::Bool { text == "Byte" || text.hasSuffix(".Byte") }
    if isElement(left), isByte(right) { return true }
    if isByte(left), isElement(right) { return true }
    return false
}

private func byteFunctionMentionsUInt8(_ node: FunctionDeclSyntax) -> Swift::Bool {
    for parameter in node.signature.parameterClause.parameters {
        if byteTypeMentionsUInt8(parameter.type) {
            return true
        }
    }
    if let returnClause = node.signature.returnClause {
        if byteTypeMentionsUInt8(returnClause.type) {
            return true
        }
    }
    return false
}

private func byteInitializerMentionsUInt8(_ node: InitializerDeclSyntax) -> Swift::Bool {
    for parameter in node.signature.parameterClause.parameters {
        if byteTypeMentionsUInt8(parameter.type) {
            return true
        }
    }
    return false
}

private func byteTypeMentionsUInt8(_ type: TypeSyntax) -> Swift::Bool {
    if let identifier = type.as(IdentifierTypeSyntax.self) {
        if Lint.Syntax.Identifier.unescaped(identifier.name.text) == "UInt8" {
            return true
        }
        if let genericArgs = identifier.genericArgumentClause {
            for arg in genericArgs.arguments {
                if let inner = arg.argument.as(TypeSyntax.self), byteTypeMentionsUInt8(inner) {
                    return true
                }
            }
        }
        return false
    }
    if let memberType = type.as(MemberTypeSyntax.self) {
        if Lint.Syntax.Identifier.unescaped(memberType.name.text) == "UInt8" {
            return true
        }
        if let genericArgs = memberType.genericArgumentClause {
            for arg in genericArgs.arguments {
                if let inner = arg.argument.as(TypeSyntax.self), byteTypeMentionsUInt8(inner) {
                    return true
                }
            }
        }
        return false
    }
    if let arrayType = type.as(ArrayTypeSyntax.self) {
        return byteTypeMentionsUInt8(arrayType.element)
    }
    if let dictionaryType = type.as(DictionaryTypeSyntax.self) {
        return byteTypeMentionsUInt8(dictionaryType.key)
            || byteTypeMentionsUInt8(dictionaryType.value)
    }
    if let optionalType = type.as(OptionalTypeSyntax.self) {
        return byteTypeMentionsUInt8(optionalType.wrappedType)
    }
    if let implicitlyUnwrapped = type.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
        return byteTypeMentionsUInt8(implicitlyUnwrapped.wrappedType)
    }
    if let attributedType = type.as(AttributedTypeSyntax.self) {
        return byteTypeMentionsUInt8(attributedType.baseType)
    }
    if let someOrAny = type.as(SomeOrAnyTypeSyntax.self) {
        return byteTypeMentionsUInt8(someOrAny.constraint)
    }
    if let tupleType = type.as(TupleTypeSyntax.self) {
        for element in tupleType.elements where byteTypeMentionsUInt8(element.type) {
            return true
        }
        return false
    }
    if let functionType = type.as(FunctionTypeSyntax.self) {
        for parameter in functionType.parameters where byteTypeMentionsUInt8(parameter.type) {
            return true
        }
        return byteTypeMentionsUInt8(functionType.returnClause.type)
    }
    return false
}
