internal import Lint
internal import SwiftSyntax

/// A file of a library or executable target: under `Sources/`, and not in a `* Test Support` target, which exists only
/// for tests.
internal func concurrencyIsSourceFile(_ path: Swift::String) -> Swift::Bool {
    guard path.hasPrefix("Sources/") || path.contains("/Sources/") else { return false }
    return !path.split(separator: "/").contains { $0.hasSuffix("Test Support") }
}

/// A file of a test target: under `Tests/`, or in a `* Test Support` target.
internal func concurrencyIsTestFile(_ path: Swift::String) -> Swift::Bool {
    path.hasPrefix("Tests/") || path.contains("/Tests/")
        || path.split(separator: "/").contains { $0.hasSuffix("Test Support") }
}

internal func concurrencyRecord(
    _ position: AbsolutePosition,
    in source: borrowing Lint.Source.Parsed,
    severity: Diagnostic.Severity,
    identifier: Swift::String,
    message: Swift::String
) -> Diagnostic.Record {
    let location = source.converter.location(for: position)
    return Diagnostic.Record(
        location: Source.Location(
            fileID: source.file.name.id,
            filePath: source.file.name.path,
            line: Text.Line.Number(UInt(location.line)),
            column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
        ),
        severity: severity,
        identifier: identifier,
        message: message
    )
}

/// The protocol `name` refines `Sendable`, directly or through a protocol the package declares.
internal func concurrencyRefinesSendable(_ name: Swift::String, index: Lint.Source.Index) -> Swift::Bool {
    var pending = [name]
    var seen: Swift::Set<Swift::String> = []
    while let next = pending.popLast() {
        let leaf = next.split(separator: ".").last.map(Swift::String.init) ?? next
        guard seen.insert(leaf).inserted else { continue }
        if leaf == "Sendable" || leaf == "Actor" || leaf == "SendableMetatype" { return true }
        pending.append(contentsOf: index.conformances[leaf] ?? [])
        pending.append(contentsOf: index.refinements[next] ?? [])
    }
    return false
}

/// The protocol `name` is declared in the package, so whether it refines `Sendable` is known.
internal func concurrencyDeclaresProtocol(_ name: Swift::String, index: Lint.Source.Index) -> Swift::Bool {
    let leaf = name.split(separator: ".").last.map(Swift::String.init) ?? name
    return index.requirements[name] != nil || index.requirements[leaf] != nil
}

/// The leaf name of a type as written: `Box` for `Box`, `Module.Box` and `Box<Int>`.
internal func concurrencyLeafName(_ type: TypeSyntax) -> Swift::String? {
    if let identifier = type.as(IdentifierTypeSyntax.self) { return identifier.name.text }
    if let member = type.as(MemberTypeSyntax.self) { return member.name.text }
    if let attributed = type.as(AttributedTypeSyntax.self) { return concurrencyLeafName(attributed.baseType) }
    return nil
}

/// The generic arguments of a type as written: `[Box]` for `Lock<Box>`.
internal func concurrencyGenericArguments(_ type: TypeSyntax) -> [TypeSyntax] {
    let clause: GenericArgumentClauseSyntax? =
        if let identifier = type.as(IdentifierTypeSyntax.self) {
            identifier.genericArgumentClause
        } else if let member = type.as(MemberTypeSyntax.self) {
            member.genericArgumentClause
        } else if let attributed = type.as(AttributedTypeSyntax.self) {
            attributed.baseType.as(IdentifierTypeSyntax.self)?.genericArgumentClause
        } else {
            nil
        }
    return clause?.arguments.compactMap { argument in
        if case .type(let type) = argument.argument { type } else { nil }
    } ?? []
}

/// The `@unchecked Sendable` entry of an inheritance clause.
internal func concurrencyUncheckedSendable(_ clause: InheritanceClauseSyntax?) -> InheritedTypeSyntax? {
    clause?.inheritedTypes.first { inherited in
        guard let attributed = inherited.type.as(AttributedTypeSyntax.self),
            concurrencyLeafName(attributed.baseType) == "Sendable"
        else { return false }
        return attributed.attributes.contains { element in
            element.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "unchecked"
        }
    }
}

/// An unfolded assignment, `target = value` or `target += value`, as the parser leaves it: the target, whether the
/// operator is compound, and the elements of the value.
internal func concurrencyAssignment(
    _ sequence: SequenceExprSyntax?
) -> (target: ExprSyntax, compound: Swift::Bool, value: [ExprSyntax])? {
    guard let sequence else { return nil }
    let elements = Swift::Array(sequence.elements)
    guard elements.count >= 3 else { return nil }
    let compound: Swift::Bool
    if elements[1].is(AssignmentExprSyntax.self) {
        compound = false
    } else if let binary = elements[1].as(BinaryOperatorExprSyntax.self), concurrencyIsCompoundAssignment(binary.operator.text) {
        compound = true
    } else {
        return nil
    }
    return (elements[0], compound, Swift::Array(elements.dropFirst(2)))
}

internal func concurrencyIsCompoundAssignment(_ text: Swift::String) -> Swift::Bool {
    text.hasSuffix("=") && !["==", "!=", "<=", ">=", "===", "!=="].contains(text)
}
