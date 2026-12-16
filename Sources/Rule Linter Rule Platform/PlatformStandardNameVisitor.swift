internal import SwiftSyntax

internal final class PlatformStandardNameVisitor: SyntaxVisitor {
    var found: [(node: Syntax, name: Swift::String)] = []
    private let shims: Swift::Set<Swift::String>

    init(shims: Swift::Set<Swift::String>) {
        self.shims = shims
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
        check(node.baseName, at: Syntax(node))
        return .visitChildren
    }

    override func visit(_ node: IdentifierTypeSyntax) -> SyntaxVisitorContinueKind {
        check(node.name, at: Syntax(node))
        return .visitChildren
    }

    override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

    private func check(_ token: TokenSyntax, at node: Syntax) {
        let name = token.text
        guard platformIsCName(name), !platformStandardNames.contains(name) else { return }
        guard token.nextToken(viewMode: .sourceAccurate)?.text != "::" else { return }
        guard !shims.contains(where: { name.hasPrefix($0) }) else { return }
        guard !platformSourced(node) else { return }
        found.append((node, name))
    }
}

internal func platformIsCName(_ name: Swift::String) -> Swift::Bool {
    let bytes = name.utf8
    guard let first = bytes.first, bytes.contains(UInt8(ascii: "_")) else { return false }
    let digit = { (byte: UInt8) in byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9") }
    let lower = { (byte: UInt8) in byte >= UInt8(ascii: "a") && byte <= UInt8(ascii: "z") }
    let upper = { (byte: UInt8) in byte >= UInt8(ascii: "A") && byte <= UInt8(ascii: "Z") }
    let underscore = UInt8(ascii: "_")
    if lower(first) { return bytes.allSatisfy { lower($0) || digit($0) || $0 == underscore } }
    if upper(first) { return bytes.allSatisfy { upper($0) || digit($0) || $0 == underscore } }
    return false
}

private func platformSourced(_ node: Syntax) -> Swift::Bool {
    var current: Syntax? = node
    while let candidate = current {
        if candidate.is(DeclSyntax.self) || candidate.is(CodeBlockItemSyntax.self) || candidate.is(MemberBlockItemSyntax.self),
            platformSource(in: candidate.leadingTrivia)
        {
            return true
        }
        current = candidate.parent
    }
    return false
}
