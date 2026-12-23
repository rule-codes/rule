#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum PlatformStandardName {}

    extension PlatformStandardName {
        internal static func found(
            in tree: SourceFileSyntax,
            shims: Swift::Set<Swift::String>
        ) -> [(node: Syntax, name: Swift::String)] {
            var found: [(node: Syntax, name: Swift::String)] = []
            Lint.Syntax.walk(in: tree) { node in
                if node.is(ImportDeclSyntax.self) { return .skipChildren }
                let token = node.as(DeclReferenceExprSyntax.self)?.baseName ?? node.as(IdentifierTypeSyntax.self)?.name
                if let token, unknown(token, at: node, shims: shims) {
                    found.append((node, token.text))
                }
                return .visitChildren
            }
            return found
        }

        private static func unknown(
            _ token: TokenSyntax,
            at node: Syntax,
            shims: Swift::Set<Swift::String>
        ) -> Swift::Bool {
            let name = token.text
            guard platformIsCName(name), !platformStandardNames.contains(name) else { return false }
            guard token.nextToken(viewMode: .sourceAccurate)?.text != "::" else { return false }
            guard !shims.contains(where: { name.hasPrefix($0) }) else { return false }
            return !platformSourced(node)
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
#endif
