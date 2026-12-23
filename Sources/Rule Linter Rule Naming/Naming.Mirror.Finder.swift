#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Naming.Mirror {
        internal enum Finder {}
    }

    extension Naming.Mirror.Finder {
        internal static func spans(in tree: SourceFileSyntax) -> [Range<AbsolutePosition>] {
            var spans: [Range<AbsolutePosition>] = []
            Lint.Syntax.walk(in: tree) { node in
                if let found = declaration(node), mirrors(found.name, in: found.uses) {
                    spans.append(node.positionAfterSkippingLeadingTrivia..<found.end)
                }
                return .visitChildren
            }
            return spans
        }

        private static func mirrors(_ name: TokenSyntax, in uses: [Syntax?]) -> Swift::Bool {
            let spelling = Naming.Mirror.spelling(name)
            guard !spelling.isEmpty else { return false }
            return uses.compactMap({ $0 }).contains { use in Naming.Mirror.Reference.found(spelling, in: use) }
        }

        private static func declaration(_ node: Syntax) -> (name: TokenSyntax, uses: [Syntax?], end: AbsolutePosition)? {
            if let node = node.as(VariableDeclSyntax.self) {
                guard node.bindings.count == 1, let binding = node.bindings.first,
                    let pattern = binding.pattern.as(IdentifierPatternSyntax.self)
                else { return nil }
                return (
                    pattern.identifier,
                    [
                        binding.initializer.map(Syntax.init), binding.typeAnnotation.map(Syntax.init),
                        binding.accessorBlock.map(Syntax.init),
                    ],
                    binding.accessorBlock?.position ?? node.endPositionBeforeTrailingTrivia
                )
            }
            if let node = node.as(FunctionDeclSyntax.self) {
                return (
                    node.name,
                    [Syntax(node.signature), node.body.map(Syntax.init)],
                    node.body?.position ?? node.endPositionBeforeTrailingTrivia
                )
            }
            if let node = node.as(TypeAliasDeclSyntax.self) {
                return (node.name, [Syntax(node.initializer)], node.endPositionBeforeTrailingTrivia)
            }
            if let node = node.as(StructDeclSyntax.self) {
                return (node.name, [node.inheritanceClause.map(Syntax.init), Syntax(node.memberBlock)], node.memberBlock.position)
            }
            if let node = node.as(EnumDeclSyntax.self) {
                return (node.name, [node.inheritanceClause.map(Syntax.init), Syntax(node.memberBlock)], node.memberBlock.position)
            }
            if let node = node.as(ClassDeclSyntax.self) {
                return (node.name, [node.inheritanceClause.map(Syntax.init), Syntax(node.memberBlock)], node.memberBlock.position)
            }
            return nil
        }
    }
#endif
