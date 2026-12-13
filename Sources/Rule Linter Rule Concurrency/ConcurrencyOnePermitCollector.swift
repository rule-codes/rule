internal import SwiftSyntax

internal final class ConcurrencyOnePermitCollector: SyntaxVisitor {
    var names: Swift::Set<Swift::String> = []

    override func visit(_ node: SequenceExprSyntax) -> SyntaxVisitorContinueKind {
        guard let assignment = concurrencyAssignment(node), !assignment.compound, assignment.value.count == 1,
            let call = assignment.value[0].as(FunctionCallExprSyntax.self), concurrencyIsOnePermit(call),
            let target = concurrencyExpressionPath(assignment.target), let name = target.last,
            target.count == 1 || target == ["self", name]
        else { return .visitChildren }
        names.insert(name)
        return .visitChildren
    }
}
