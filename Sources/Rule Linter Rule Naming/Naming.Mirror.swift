internal import SwiftSyntax

extension Naming {
    /// The declarations of a file that mirror a foreign C interface: each takes its name from a C declaration that
    /// it uses itself. `public static let EXDEV = Self.posix(Darwin.EXDEV)` mirrors `EXDEV` of the C library, and
    /// `public typealias DWORD = WinSDK.DWORD` mirrors `DWORD` of Win32: their names keep the C interface's
    /// spelling.
    ///
    /// A declaration mirrors when its name, as written, is the name of a reference in its own initializer, body,
    /// accessors, signature, aliased type, inheritance clause or members, and that reference is qualified by a
    /// platform C module (`Darwin.EXDEV`, `WinSDK.DWORD`). The reference must be qualified: inside a declaration,
    /// its own name unqualified is the declaration itself, so a mirror names its C original through the module. A
    /// package's own C target does not count: its shims are the package's own words.
    internal enum Mirror {}
}

extension Naming.Mirror {
    /// The modules through which Swift imports a platform's C interface.
    internal static let modules: Swift::Set<Swift::String> = [
        "Android", "Bionic", "CRT", "Darwin", "Glibc", "Musl", "WASILibc", "WinSDK", "ucrt",
    ]

    /// The part of each mirroring declaration that its naming findings point into: from its first token to its
    /// body, member block or accessors, which hold declarations of their own.
    internal static func spans(
        in tree: SourceFileSyntax,
        converter: SourceLocationConverter
    ) -> [(start: SourceLocation, end: SourceLocation)] {
        let finder = Finder(viewMode: .sourceAccurate)
        finder.walk(tree)
        return finder.spans.map { span in
            (converter.location(for: span.lowerBound), converter.location(for: span.upperBound))
        }
    }

    /// The name a declaration declares, without backticks.
    internal static func spelling(_ token: TokenSyntax) -> Swift::String {
        token.text.filter { $0 != "`" }
    }
}

extension Naming.Mirror {
    /// The declarations that use a C declaration of their own name.
    internal final class Finder: SyntaxVisitor {
        var spans: [Range<AbsolutePosition>] = []

        private func mirror(_ node: some SyntaxProtocol, name: TokenSyntax, uses: [Syntax?], end: AbsolutePosition) {
            let spelling = Naming.Mirror.spelling(name)
            guard !spelling.isEmpty else { return }
            let reference = Reference(name: spelling)
            for use in uses.compactMap({ $0 }) where !reference.found {
                reference.walk(use)
            }
            guard reference.found else { return }
            spans.append(node.positionAfterSkippingLeadingTrivia..<end)
        }

        override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
            guard node.bindings.count == 1, let binding = node.bindings.first,
                let pattern = binding.pattern.as(IdentifierPatternSyntax.self)
            else { return .visitChildren }
            mirror(
                node,
                name: pattern.identifier,
                uses: [
                    binding.initializer.map(Syntax.init), binding.typeAnnotation.map(Syntax.init),
                    binding.accessorBlock.map(Syntax.init),
                ],
                end: binding.accessorBlock?.position ?? node.endPositionBeforeTrailingTrivia
            )
            return .visitChildren
        }

        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            mirror(
                node,
                name: node.name,
                uses: [Syntax(node.signature), node.body.map(Syntax.init)],
                end: node.body?.position ?? node.endPositionBeforeTrailingTrivia
            )
            return .visitChildren
        }

        override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind {
            mirror(node, name: node.name, uses: [Syntax(node.initializer)], end: node.endPositionBeforeTrailingTrivia)
            return .visitChildren
        }

        override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
            mirror(
                node,
                name: node.name,
                uses: [node.inheritanceClause.map(Syntax.init), Syntax(node.memberBlock)],
                end: node.memberBlock.position
            )
            return .visitChildren
        }

        override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
            mirror(
                node,
                name: node.name,
                uses: [node.inheritanceClause.map(Syntax.init), Syntax(node.memberBlock)],
                end: node.memberBlock.position
            )
            return .visitChildren
        }

        override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
            mirror(
                node,
                name: node.name,
                uses: [node.inheritanceClause.map(Syntax.init), Syntax(node.memberBlock)],
                end: node.memberBlock.position
            )
            return .visitChildren
        }
    }
}

extension Naming.Mirror {
    /// Whether a piece of syntax names `name` of a platform C module: `Darwin.EXDEV` in an expression, `WinSDK.DWORD`
    /// as a type.
    internal final class Reference: SyntaxVisitor {
        let name: Swift::String
        var found = false

        init(name: Swift::String) {
            self.name = name
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
            if Naming.Mirror.spelling(node.declName.baseName) == name,
                let base = node.base?.as(DeclReferenceExprSyntax.self),
                Naming.Mirror.modules.contains(base.baseName.text)
            {
                found = true
            }
            return found ? .skipChildren : .visitChildren
        }

        override func visit(_ node: MemberTypeSyntax) -> SyntaxVisitorContinueKind {
            if Naming.Mirror.spelling(node.name) == name,
                let base = node.baseType.as(IdentifierTypeSyntax.self),
                Naming.Mirror.modules.contains(base.name.text)
            {
                found = true
            }
            return found ? .skipChildren : .visitChildren
        }
    }
}
