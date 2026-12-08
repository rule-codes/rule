public import Lint
internal import SwiftSyntax

extension Lint.Rule {

    public static let `product root type` = Lint.Rule(
        id: "product root type",
        default: .warning,
        suppression: .both,
        controls: [
            .init(
                id: "product root type bare top level struct",
                source: "public struct Flame {}",
                path: "Sources/The Kite/Flame.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "product root type package bare enum",
                source: "package enum Scenes {}",
                path: "Sources/The Kite Stills/Scenes.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "product root type product namespace allowed",
                source: "public enum The_Kite {}",
                path: "Sources/The Kite/The_Kite.swift",
                expectation: .clean
            ),
            .init(
                id: "product root type target namespace allowed for schema",
                source: "public enum Acme_Books_Schema {}",
                path: "Sources/Acme Books Schema/Acme_Books_Schema.swift",
                expectation: .clean
            ),
            .init(
                id: "product root type nested extension allowed",
                source: "extension The_Kite {\n    public struct Flame {}\n}",
                path: "Sources/The Kite/The_Kite.Flame.swift",
                expectation: .clean
            ),
            .init(
                id: "product root type internal type allowed",
                source: "struct Helper {}",
                path: "Sources/The Kite/Helper.swift",
                expectation: .clean
            ),
            .init(
                id: "product root type tests exempt",
                source: "public struct Fixture {}",
                path: "Tests/The Kite Tests/Fixture.swift",
                expectation: .clean
            ),
            .init(
                id: "product root type test support exempt",
                source: "public struct Fixture {}",
                path: "Sources/The Kite Test Support/Fixture.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard let target = productRootSourceTarget(of: source.file.name.path),
                !target.hasSuffix("Test Support"),
                !target.split(separator: " ").contains(where: {
                    $0 == "Macro" || $0 == "Macros" || $0 == "Plugin" || $0 == "Plugins"
                })
            else {
                return []
            }
            let visitor = ProductRootTypeVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter,
                target: target
            )
            visitor.walk(source.tree)
            return visitor.matches
        }
    )
}

private func productRootSourceTarget(of filePath: Swift::String) -> Swift::String? {
    let parts = filePath.split(separator: "/", omittingEmptySubsequences: true)
    guard let index = parts.firstIndex(of: "Sources") else { return nil }
    let next = parts.index(after: index)
    guard next < parts.index(before: parts.endIndex) else { return nil }
    return Swift::String(parts[next])
}

private func productRootAllows(_ name: Swift::String, in target: Swift::String) -> Swift::Bool {
    if name.hasPrefix("_") { return true }
    let candidate = name.filter { $0 != "_" && $0 != "`" }.lowercased()
    let words = target.split(separator: " ").map { $0.lowercased() }
    var prefix = ""
    for word in words {
        prefix += word
        if candidate == prefix { return true }
    }
    return false
}

private final class ProductRootTypeVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    let target: Swift::String
    var matches: [Diagnostic.Record] = []

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        target: Swift::String
    ) {
        self.source = source
        self.severity = severity
        self.converter = converter
        self.target = target
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: SourceFileSyntax) -> SyntaxVisitorContinueKind {
        inspect(node.statements)
        return .skipChildren
    }

    private func inspect(_ statements: CodeBlockItemListSyntax) {
        for statement in statements {
            guard let decl = statement.item.as(DeclSyntax.self) else { continue }
            if let conditional = decl.as(IfConfigDeclSyntax.self) {
                for clause in conditional.clauses {
                    if case .statements(let nested) = clause.elements {
                        inspect(nested)
                    }
                }
                continue
            }
            let declared: (token: TokenSyntax, modifiers: DeclModifierListSyntax)? =
                if let node = decl.as(StructDeclSyntax.self) {
                    (node.name, node.modifiers)
                } else if let node = decl.as(EnumDeclSyntax.self) {
                    (node.name, node.modifiers)
                } else if let node = decl.as(ClassDeclSyntax.self) {
                    (node.name, node.modifiers)
                } else if let node = decl.as(ActorDeclSyntax.self) {
                    (node.name, node.modifiers)
                } else if let node = decl.as(ProtocolDeclSyntax.self) {
                    (node.name, node.modifiers)
                } else {
                    nil
                }
            guard let declared,
                declared.modifiers.contains(where: {
                    $0.name.tokenKind == .keyword(.public)
                        || $0.name.tokenKind == .keyword(.open)
                        || $0.name.tokenKind == .keyword(.package)
                })
            else { continue }
            let name = declared.token.text.filter { $0 != "`" }
            guard !productRootAllows(name, in: target) else { continue }
            let location = converter.location(for: declared.token.positionAfterSkippingLeadingTrivia)
            matches.append(
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.name.id,
                        filePath: source.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "product root type",
                    message: "[product root type] [G3]: `\(target)` declares bare top-level type `\(name)`. "
                        + "Product types nest under the product's root enum."
                )
            )
        }
    }
}
