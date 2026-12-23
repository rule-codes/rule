#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Idiom {
        struct Copy {
            let target: Swift::String
            let origin: Origin
            let position: AbsolutePosition
        }
    }

    extension Idiom.Copy {
        static let fewest = 5

        static func rows(in tree: SourceFileSyntax) -> [Row] {
            let assigned = Lint.Syntax.collect(CodeBlockItemListSyntax.self, in: tree).flatMap { items in
                let copies = items.map { Self(assignment: $0.item) }
                let admits = initializes(items) && copies.allSatisfy { $0?.origin == .parameter }
                let changes = items.parent?.is(ClosureExprSyntax.self) == true
                return rows(copies.map { $0?.origin == .parameter ? (admits ? $0 : nil) : (changes ? nil : $0) })
            }
            guard isTabled(tree) else { return assigned.filter { $0.origin == .parameter } }
            let passed = Lint.Syntax.collect(LabeledExprListSyntax.self, in: tree).flatMap { arguments in
                selects(arguments) ? [] : rows(arguments.map { Self(argument: $0) }.map { $0?.origin == .parameter ? nil : $0 })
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

        private static func initializes(_ items: CodeBlockItemListSyntax) -> Swift::Bool {
            guard let body = items.parent?.as(CodeBlockSyntax.self), let initializer = body.parent?.as(InitializerDeclSyntax.self) else { return false }
            var node = initializer.parent
            while let current = node {
                if current.is(StructDeclSyntax.self) { return true }
                if current.isProtocol((any DeclGroupSyntax).self) { return false }
                node = current.parent
            }
            return false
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
            self.init(target: base.trimmedDescription, origin: origin, position: sequence.positionAfterSkippingLeadingTrivia)
        }

        init?(argument: LabeledExprSyntax) {
            guard let label = argument.label, let origin = Origin(of: label, in: argument.expression) else { return nil }
            self.init(target: "", origin: origin, position: argument.positionAfterSkippingLeadingTrivia)
        }
    }
#endif
