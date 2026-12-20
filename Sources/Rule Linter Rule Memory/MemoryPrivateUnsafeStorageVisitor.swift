public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `unsafe storage visibility` = Lint.Rule(
        id: "unsafe storage visibility",
        default: .warning,
        controls: [
            .init(
                id: "unsafe storage visibility public pointer",
                source: """
                    struct Buffer {
                      public let storage: UnsafeMutablePointer<UInt8>
                    }
                    """,
                path: "Controls/UnsafeStorageVisibility.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unsafe storage visibility private pointer",
                source: """
                    struct Buffer {
                      private let storage: UnsafeMutablePointer<UInt8>
                    }
                    """,
                path: "Controls/UnsafeStorageVisibilityPrivate.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = MemoryPrivateUnsafeStorageVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            return visitor.matches(in: source.tree)
        }
    )
}

@usableFromInline
internal let `unsafe storage visibility message`: Swift::String =
    "[unsafe storage visibility] [MEM-SAFE-023]: public stored properties of unsafe "
    + "pointer types MUST be `private` / `internal`, or annotated `@unsafe` to "
    + "signal a deliberate escape hatch. Public pointer storage on an Escapable "
    + "wrapper leaks dangling-pointer risk past the wrapper's lifetime. Prefer "
    + "exposing a `Span` view; reserve `@unsafe` for explicit escape hatches."

@usableFromInline
internal let `unsafe pointer types`: Swift::Set<Swift::String> = [
    "UnsafePointer",
    "UnsafeMutablePointer",
    "UnsafeRawPointer",
    "UnsafeMutableRawPointer",
    "UnsafeBufferPointer",
    "UnsafeMutableBufferPointer",
    "UnsafeRawBufferPointer",
    "UnsafeMutableRawBufferPointer",
]

internal func isUnsafePointerType(_ type: TypeSyntax) -> Bool {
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
    if let identifier = current.as(IdentifierTypeSyntax.self) {
        return `unsafe pointer types`.contains(identifier.name.text)
    }
    if let member = current.as(MemberTypeSyntax.self) {
        return `unsafe pointer types`.contains(member.name.text)
    }
    return false
}

internal struct MemoryPrivateUnsafeStorageVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
}

extension MemoryPrivateUnsafeStorageVisitor {

    func matches(in tree: some SyntaxProtocol) -> [Diagnostic.Record] {
        Lint.Syntax.collect(
            VariableDeclSyntax.self,
            in: tree,
            where: { node in
                hasPublicModifier(node.modifiers) && !hasUnsafeAttribute(node.attributes)
            }
        )
        .flatMap { node in
            node.bindings.compactMap { binding -> Diagnostic.Record? in
                guard let typeAnnotation = binding.typeAnnotation,
                    isUnsafePointerType(typeAnnotation.type)
                else { return nil }
                let location = converter.location(
                    for: binding.pattern.positionAfterSkippingLeadingTrivia
                )
                return Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.name.id,
                        filePath: source.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "unsafe storage visibility",
                    message: `unsafe storage visibility message`
                )
            }
        }
    }

    private func hasPublicModifier(_ modifiers: DeclModifierListSyntax) -> Bool {
        modifiers.contains { modifier in
            switch modifier.name.tokenKind {
            case .keyword(.public), .keyword(.open): return true
            default: return false
            }
        }
    }

    private func hasUnsafeAttribute(_ attributes: AttributeListSyntax) -> Bool {
        attributes.contains { attribute in
            attribute.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "unsafe"
        }
    }
}
