public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `type transform placement` = Lint.Rule(
        id: "type transform placement",
        default: .warning,
        controls: [
            .init(
                id: "type transform placement executor witness",
                source: "final class Loop: SerialExecutor { func asUnownedSerialExecutor() -> UnownedSerialExecutor { UnownedSerialExecutor(ordinary: self) } }",
                path: "Sources/Structure Core/Loop.swift",
                expectation: .clean
            ),
            .init(
                id: "type transform placement instance conversion",
                source: "extension Source { func toTarget() -> Target { fatalError() } }",
                path: "Sources/Structure Core/Source.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "type transform placement target static conversion",
                source: "extension Target { static func from(_ source: Source) -> Target { fatalError() } }",
                path: "Sources/Structure Core/Target.swift",
                expectation: .clean
            ),
            .init(
                id: "type transform placement protocol requirement",
                source: "protocol Conversion { func toTarget() -> Target }",
                path: "Sources/Structure Core/Conversion.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = StructureTypeTransformPlacementVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            return visitor.matches(in: source.tree)
        }
    )
}

@usableFromInline
internal let structureTypeTransformPlacementMessage: Swift::String =
    "[type transform placement] [PATTERN-012]: instance method `to<Type>()` "
    + "/ `as<Type>()` returning the matching type is the type-transformation "
    + "anti-pattern. Move the conversion to an `init(_ source: Source)` on the "
    + "target type or a static method (`Target.from(_ source: Source)`) so the "
    + "canonical conversion site lives with the target."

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

internal struct StructureTypeTransformPlacementVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
}

extension StructureTypeTransformPlacementVisitor {

    func matches(in tree: some SyntaxProtocol) -> [Diagnostic.Record] {
        Lint.Syntax.collect(FunctionDeclSyntax.self, in: tree, skipping: { $0.is(ProtocolDeclSyntax.self) })
            .compactMap(match)
    }

    private func match(_ node: FunctionDeclSyntax) -> Diagnostic.Record? {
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
        let location = converter.location(
            for: node.funcKeyword.positionAfterSkippingLeadingTrivia
        )
        return Diagnostic.Record(
            location: Source.Location(
                fileID: source.name.id,
                filePath: source.name.path,
                line: Text.Line.Number(UInt(location.line)),
                column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
            ),
            severity: severity,
            identifier: "type transform placement",
            message: structureTypeTransformPlacementMessage
        )
    }
}
