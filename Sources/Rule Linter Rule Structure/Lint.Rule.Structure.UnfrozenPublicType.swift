public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `unfrozen public type` = Lint.Rule(
        id: "unfrozen public type",
        default: .error,
        suppression: .next,
        controls: [
            .init(
                id: "unfrozen public type struct",
                source: "public struct Value { public let count: Int }",
                path: "Sources/Structure Core/Value.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unfrozen public type enum and nested struct",
                source: "public enum Shape { public struct Corner {} }",
                path: "Sources/Structure Core/Shape.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "unfrozen public type frozen",
                source: "@frozen public struct Value { public let count: Int }\n@frozen public enum Shape { case circle }",
                path: "Sources/Structure Core/Value.swift",
                expectation: .clean
            ),
            .init(
                id: "unfrozen public type public extension",
                source: "public extension Shape { struct Corner {} }",
                path: "Sources/Structure Core/Shape.Corner.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unfrozen public type not public",
                source: "struct Value {}\nenum Shape { public struct Corner {} }\npublic final class Box {}\npackage struct Shared {}",
                path: "Sources/Structure Core/Value.swift",
                expectation: .clean
            ),
            .init(
                id: "unfrozen public type test",
                source: "public struct Fixture {}",
                path: "Tests/Structure Core Tests/Fixture.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard structureUnfrozenPublicTypeApplies(source.file.name.path) else { return [] }
            let visitor = StructureUnfrozenPublicTypeVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            return visitor.found.map { position in
                let location = source.converter.location(for: position)
                return Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "unfrozen public type",
                    message: structureUnfrozenPublicTypeMessage
                )
            }
        },
        repair: { source in
            guard structureUnfrozenPublicTypeApplies(source.file.name.path) else { return .unchanged }
            let visitor = StructureUnfrozenPublicTypeVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            guard !visitor.insertions.isEmpty else { return .unchanged }
            var bytes = Swift::Array(source.tree.description.utf8)
            for offset in visitor.insertions.sorted(by: >) {
                bytes.insert(contentsOf: "@frozen ".utf8, at: offset)
            }
            return .edits([.rewrite(path: source.path, contents: Swift::String(decoding: bytes, as: UTF8.self))])
        }
    )
}

@usableFromInline
internal let structureUnfrozenPublicTypeMessage: Swift::String =
    "[unfrozen public type]: every public struct and enum is `@frozen`, so its layout and its cases are part "
    + "of its interface and a client compiles against them directly. Write `@frozen` before the access "
    + "modifier (`rule codes lint --fix` does). Where a stored property's type is not public, mark that type "
    + "`@usableFromInline`. Where `@frozen` is not possible, write `// swift-linter:disable:next unfrozen "
    + "public type` with a `// REASON:` line."

internal func structureUnfrozenPublicTypeApplies(_ path: Swift::String) -> Swift::Bool {
    path.hasPrefix("Sources/") || path.contains("/Sources/")
}

internal func structureIsFrozen(_ attributes: AttributeListSyntax) -> Swift::Bool {
    attributes.contains { element in
        guard let attribute = element.as(AttributeSyntax.self) else { return false }
        let name = attribute.attributeName.trimmedDescription
        return name == "frozen" || name == "_fixed_layout"
    }
}

internal func structureAccess(_ modifiers: DeclModifierListSyntax) -> Swift::String? {
    for modifier in modifiers where modifier.detail == nil {
        switch modifier.name.tokenKind {
        case .keyword(.public), .keyword(.open): return "public"
        case .keyword(.package), .keyword(.internal), .keyword(.fileprivate), .keyword(.private): return "hidden"
        default: continue
        }
    }
    return nil
}

internal func structureIsEffectivelyPublic(_ node: Syntax, modifiers: DeclModifierListSyntax) -> Swift::Bool {
    let own = structureAccess(modifiers)
    if own == "hidden" { return false }
    var current = node.parent
    while let candidate = current {
        if let extensionDecl = candidate.as(ExtensionDeclSyntax.self) {
            return own == "public" || structureAccess(extensionDecl.modifiers) == "public"
        }
        if let decl = candidate.asProtocol((any DeclGroupSyntax).self) {
            guard own == "public" else { return false }
            return structureIsEffectivelyPublic(candidate, modifiers: decl.modifiers)
        }
        if candidate.is(FunctionDeclSyntax.self) || candidate.is(ClosureExprSyntax.self)
            || candidate.is(AccessorBlockSyntax.self) || candidate.is(CodeBlockSyntax.self)
        {
            return false
        }
        current = candidate.parent
    }
    return own == "public"
}

internal final class StructureUnfrozenPublicTypeVisitor: SyntaxVisitor {
    var found: [AbsolutePosition] = []
    var insertions: [Swift::Int] = []

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        check(Syntax(node), attributes: node.attributes, modifiers: node.modifiers, keyword: node.structKeyword)
        return .visitChildren
    }

    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        check(Syntax(node), attributes: node.attributes, modifiers: node.modifiers, keyword: node.enumKeyword)
        return .visitChildren
    }

    private func check(
        _ node: Syntax,
        attributes: AttributeListSyntax,
        modifiers: DeclModifierListSyntax,
        keyword: TokenSyntax
    ) {
        guard !structureIsFrozen(attributes), structureIsEffectivelyPublic(node, modifiers: modifiers) else { return }
        found.append(keyword.positionAfterSkippingLeadingTrivia)
        let first = modifiers.first?.positionAfterSkippingLeadingTrivia ?? keyword.positionAfterSkippingLeadingTrivia
        insertions.append(first.utf8Offset)
    }
}
