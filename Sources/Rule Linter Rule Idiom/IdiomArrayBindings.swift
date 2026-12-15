internal import Lint
internal import SwiftSyntax

internal final class IdiomArrayBindings: SyntaxVisitor {
    var arrays: Swift::Set<Swift::String> = []
    var others: Swift::Set<Swift::String> = []

    init() {
        super.init(viewMode: .sourceAccurate)
    }

    var names: Swift::Set<Swift::String> { arrays.subtracting(others) }

    private func record(_ name: Swift::String, array: Swift::Bool) {
        if array { arrays.insert(name) } else { others.insert(name) }
    }

    override func visit(_ node: FunctionParameterSyntax) -> SyntaxVisitorContinueKind {
        record((node.secondName ?? node.firstName).text, array: idiomIsArrayType(node.type))
        return .visitChildren
    }

    override func visit(_ node: ClosureParameterSyntax) -> SyntaxVisitorContinueKind {
        record((node.secondName ?? node.firstName).text, array: node.type.map(idiomIsArrayType) ?? false)
        return .visitChildren
    }

    override func visit(_ node: ClosureShorthandParameterSyntax) -> SyntaxVisitorContinueKind {
        record(node.name.text, array: false)
        return .visitChildren
    }

    override func visit(_ node: PatternBindingSyntax) -> SyntaxVisitorContinueKind {
        guard let name = node.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { return .visitChildren }
        if let annotation = node.typeAnnotation {
            record(name, array: idiomIsArrayType(annotation.type))
        } else {
            record(name, array: node.initializer?.value.is(ArrayExprSyntax.self) ?? false)
        }
        return .visitChildren
    }
}
