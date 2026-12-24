#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Idiom {
        struct Copy {
            let target: Swift::String
            let field: Swift::String
            let origin: Origin
            let position: AbsolutePosition
        }
    }

    extension Idiom.Copy {
        static let fewest = 5

        static func rows(in tree: SourceFileSyntax) -> [Row] {
            let assigned = Lint.Syntax.collect(CodeBlockItemListSyntax.self, in: tree).flatMap { items in
                let copies = items.map { Self(assignment: $0.item) }
                let admits = writes(items, copies)
                let changes = items.parent?.is(ClosureExprSyntax.self) == true
                return rows(copies.map { $0?.origin == .parameter ? (admits ? $0 : nil) : (changes ? nil : $0) })
            }
            guard isTabled(tree) else { return assigned.filter { $0.origin == .parameter } }
            let tables = tables(in: tree)
            let passed = Lint.Syntax.collect(LabeledExprListSyntax.self, in: tree).flatMap { arguments in
                selects(arguments)
                    ? []
                    : rows(arguments.map { Self(argument: $0) }.map { $0?.origin == .parameter ? nil : $0 })
                        .filter { !lacks(arguments, row: $0, tables: tables) }
            }
            return (assigned + passed).sorted { $0.first < $1.first }
        }

        private static func rows(_ copies: [Self?]) -> [Row] {
            var rows: [Row] = []
            var run: [Self] = []
            for copy in copies + [nil] {
                if let copy, let last = run.last, last.target == copy.target, last.origin == copy.origin {
                    run.append(copy)
                    continue
                }
                if let first = run.first, run.count >= fewest {
                    rows.append(.init(first: first.position, count: run.count, origin: first.origin))
                }
                run = copy.map { [$0] } ?? []
            }
            return rows
        }

        private static func selects(_ arguments: LabeledExprListSyntax) -> Swift::Bool {
            guard let callee = arguments.parent?.as(FunctionCallExprSyntax.self)?.calledExpression else { return false }
            return (callee.as(MemberAccessExprSyntax.self)?.declName ?? callee.as(DeclReferenceExprSyntax.self))?.baseName.text == "Columns"
        }

        private static func isTabled(_ tree: SourceFileSyntax) -> Swift::Bool {
            Lint.Syntax.collect(AttributeSyntax.self, in: tree).contains { ["Table", "Selection"].contains($0.attributeName.trimmedDescription) }
        }

        private static func writes(_ items: CodeBlockItemListSyntax, _ copies: [Self?]) -> Swift::Bool {
            let names = copies.compactMap { copy in copy.flatMap { $0.origin == .parameter && $0.target == "self" ? $0.field : nil } }
            guard names.count == copies.count, let initializer = Initializer(items) else { return false }
            return initializer.isWritten(assigning: names)
        }
    }

    extension Idiom.Copy {
        init?(assignment item: CodeBlockItemSyntax.Item) {
            guard let sequence = item.as(SequenceExprSyntax.self) else { return nil }
            let parts = Swift::Array(sequence.elements)
            guard parts.count == 3, parts[1].is(AssignmentExprSyntax.self),
                let target = parts[0].as(MemberAccessExprSyntax.self), let base = target.base,
                let origin = Origin(of: target.declName.baseName, in: parts[2])
            else { return nil }
            self.init(
                target: base.trimmedDescription,
                field: Lint.Syntax.Identifier.unescaped(target.declName.baseName.text),
                origin: origin,
                position: sequence.positionAfterSkippingLeadingTrivia
            )
        }

        init?(argument: LabeledExprSyntax) {
            guard let label = argument.label, let origin = Origin(of: label, in: argument.expression) else { return nil }
            self.init(
                target: "",
                field: Lint.Syntax.Identifier.unescaped(label.text),
                origin: origin,
                position: argument.positionAfterSkippingLeadingTrivia
            )
        }
    }
#endif
