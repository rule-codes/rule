#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal final class IdiomIterationIntentRewriter: SyntaxRewriter {
        let arrays: Swift::Set<Swift::String>
        var changed: Swift::Bool = false

        init(arrays: Swift::Set<Swift::String>) {
            self.arrays = arrays
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: ForStmtSyntax) -> StmtSyntax {
            let visited = super.visit(node)
            guard let loop = visited.as(ForStmtSyntax.self),
                let counted = idiomCountedLoop(loop),
                idiomCounterOnlySubscripts(loop, collection: counted.collection),
                let name = idiomCollectionName(counted.collection), arrays.contains(name)
            else { return visited }
            var sequence = ExprSyntax(
                MemberAccessExprSyntax(base: counted.collection.trimmed, name: .identifier("indices"))
            )
            if counted.reversed {
                sequence = ExprSyntax(
                    FunctionCallExprSyntax(
                        calledExpression: ExprSyntax(MemberAccessExprSyntax(base: sequence, name: .identifier("reversed"))),
                        leftParen: .leftParenToken(),
                        arguments: LabeledExprListSyntax([]),
                        rightParen: .rightParenToken()
                    )
                )
            }
            changed = true
            return StmtSyntax(
                loop.with(
                    \.sequence,
                    sequence.with(\.leadingTrivia, loop.sequence.leadingTrivia).with(\.trailingTrivia, loop.sequence.trailingTrivia)
                )
            )
        }
    }

    internal func idiomCollectionName(_ collection: ExprSyntax) -> Swift::String? {
        if let reference = collection.as(DeclReferenceExprSyntax.self) { return reference.baseName.text }
        guard let member = collection.as(MemberAccessExprSyntax.self),
            member.base?.as(DeclReferenceExprSyntax.self)?.baseName.tokenKind == .keyword(.self)
        else { return nil }
        return member.declName.baseName.text
    }

    internal let idiomArrayTypeNames: Swift::Set<Swift::String> = ["Array", "ContiguousArray", "ArraySlice", "Span"]

    internal func idiomIsArrayType(_ type: TypeSyntax) -> Swift::Bool {
        if let attributed = type.as(AttributedTypeSyntax.self) { return idiomIsArrayType(attributed.baseType) }
        if type.is(ArrayTypeSyntax.self) { return true }
        if let identifier = type.as(IdentifierTypeSyntax.self) { return idiomArrayTypeNames.contains(identifier.name.text) }
        if let member = type.as(MemberTypeSyntax.self) {
            return member.baseType.trimmedDescription == "Swift" && idiomArrayTypeNames.contains(member.name.text)
        }
        return false
    }

    internal func idiomArrayBindings(_ tree: some SyntaxProtocol) -> Swift::Set<Swift::String> {
        var arrays: Swift::Set<Swift::String> = []
        var others: Swift::Set<Swift::String> = []
        func record(_ name: Swift::String, array: Swift::Bool) {
            if array { arrays.insert(name) } else { others.insert(name) }
        }
        Lint.Syntax.walk(in: tree) { node in
            if let node = node.as(FunctionParameterSyntax.self) {
                record((node.secondName ?? node.firstName).text, array: idiomIsArrayType(node.type))
            } else if let node = node.as(ClosureParameterSyntax.self) {
                record((node.secondName ?? node.firstName).text, array: node.type.map(idiomIsArrayType) ?? false)
            } else if let node = node.as(ClosureShorthandParameterSyntax.self) {
                record(node.name.text, array: false)
            } else if let node = node.as(PatternBindingSyntax.self),
                let name = node.pattern.as(IdentifierPatternSyntax.self)?.identifier.text
            {
                if let annotation = node.typeAnnotation {
                    record(name, array: idiomIsArrayType(annotation.type))
                } else {
                    record(name, array: node.initializer?.value.is(ArrayExprSyntax.self) ?? false)
                }
            }
            return .visitChildren
        }
        return arrays.subtracting(others)
    }
#endif
