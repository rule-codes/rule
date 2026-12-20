public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `wrapper backing exposed` = Lint.Rule(
        id: "wrapper backing exposed",
        default: .warning,
        controls: [
            .init(
                id: "wrapper backing exposed protocol requirement witness",
                source: "public protocol _OptionalProtocol<Wrapped> { associatedtype Wrapped; var _wrapped: Wrapped? { get } }\n"
                    + "extension Optional: _OptionalProtocol { public var _wrapped: Wrapped? { self } }",
                path: "Sources/Structure Core/Optional.swift",
                expectation: .clean
            ),
            .init(
                id: "wrapper backing exposed public backing without a requirement",
                source: "public struct Box { public var _backing: Int }",
                path: "Sources/Structure Core/Box.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "wrapper backing exposed internal backing",
                source: "struct Wrapper { var _backing: Int }",
                path: "Sources/Structure Core/Wrapper.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "wrapper backing exposed private backing",
                source: "struct Wrapper { private var _backing: Int }",
                path: "Sources/Structure Core/Wrapper.swift",
                expectation: .clean
            ),
            .init(
                id: "wrapper backing exposed file scope",
                source: "var _backing: Int = 0",
                path: "Sources/Structure Core/Backing.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = StructureWrapperBackingExposedVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter,
                index: source.index
            )
            return visitor.matches(in: source.tree)
        }
    )
}

@usableFromInline
internal let structureWrapperBackingExposedMessage: Swift::String =
    "[wrapper backing exposed] [API-IMPL-011]: wrapper backing property "
    + "(`_backing` / `_wrapped` / `_underlying`) is exposed at non-private "
    + "visibility — consumers will reach through (`wrapper._backing.run { … }`) "
    + "for any operation the wrapper itself doesn't surface, and the wrapper "
    + "looks fake. Make the property `private` (or `fileprivate`), and own the "
    + "primary operation on the wrapper directly. `@usableFromInline` is exempt."

internal let structureWrapperBackingExposedTrackedNames: Swift::Set<Swift::String> = [
    "_backing",
    "_wrapped",
    "_underlying",
]

internal func structureWrapperBackingExposedHasPrivateOrFilePrivate(
    _ modifiers: DeclModifierListSyntax
) -> Swift::Bool {
    for modifier in modifiers {
        switch modifier.name.tokenKind {
        case .keyword(.private), .keyword(.fileprivate):
            if modifier.detail == nil {
                return true
            }

        default:
            continue
        }
    }
    return false
}

internal func structureWrapperBackingExposedHasUsableFromInline(
    _ attributes: AttributeListSyntax
)
    -> Swift::Bool
{
    for attribute in attributes {
        guard let attr = attribute.as(AttributeSyntax.self) else { continue }
        if attr.attributeName.trimmedDescription == "usableFromInline" {
            return true
        }
    }
    return false
}

internal struct StructureWrapperBackingExposedVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    let index: Lint.Source.Index
}

extension StructureWrapperBackingExposedVisitor {

    func matches(in tree: some SyntaxProtocol) -> [Diagnostic.Record] {
        Lint.Syntax.collect(VariableDeclSyntax.self, in: tree).compactMap(match)
    }

    private static func isInsideType(_ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            if candidate.is(StructDeclSyntax.self) || candidate.is(ClassDeclSyntax.self)
                || candidate.is(ActorDeclSyntax.self) || candidate.is(EnumDeclSyntax.self)
                || candidate.is(ExtensionDeclSyntax.self)
            {
                return true
            }
            current = candidate.parent
        }
        return false
    }

    private func witnessesRequirement(_ name: Swift::String, _ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            let owner: Swift::String? =
                if let decl = candidate.as(ExtensionDeclSyntax.self) {
                    decl.extendedType.trimmedDescription
                } else if let decl = candidate.as(StructDeclSyntax.self) {
                    decl.name.text
                } else if let decl = candidate.as(EnumDeclSyntax.self) {
                    decl.name.text
                } else if let decl = candidate.as(ClassDeclSyntax.self) {
                    decl.name.text
                } else {
                    nil
                }
            if let owner { return index.witnesses(requirement: name, on: owner) }
            current = candidate.parent
        }
        return false
    }

    private func match(_ node: VariableDeclSyntax) -> Diagnostic.Record? {
        guard Self.isInsideType(Syntax(node)) else { return nil }
        if structureWrapperBackingExposedHasPrivateOrFilePrivate(node.modifiers) {
            return nil
        }
        if structureWrapperBackingExposedHasUsableFromInline(node.attributes) {
            return nil
        }
        for binding in node.bindings {
            guard let identifier = binding.pattern.as(IdentifierPatternSyntax.self) else {
                continue
            }
            guard
                structureWrapperBackingExposedTrackedNames.contains(
                    identifier.identifier.text
                )
            else { continue }
            guard !witnessesRequirement(identifier.identifier.text, Syntax(node)) else { continue }
            let location = converter.location(
                for: node.bindingSpecifier.positionAfterSkippingLeadingTrivia
            )
            return Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "wrapper backing exposed",
                message: structureWrapperBackingExposedMessage
            )
        }
        return nil
    }
}
