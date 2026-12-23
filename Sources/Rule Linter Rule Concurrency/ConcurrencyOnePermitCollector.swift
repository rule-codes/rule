#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal func concurrencyOnePermitNames(in root: some SyntaxProtocol) -> Swift::Set<Swift::String> {
        var names: Swift::Set<Swift::String> = []
        for node in Lint.Syntax.collect(SequenceExprSyntax.self, in: root) {
            guard let assignment = concurrencyAssignment(node), !assignment.compound, assignment.value.count == 1,
                let call = assignment.value[0].as(FunctionCallExprSyntax.self), concurrencyIsOnePermit(call),
                let target = concurrencyExpressionPath(assignment.target), let name = target.last,
                target.count == 1 || target == ["self", name]
            else { continue }
            names.insert(name)
        }
        return names
    }
#endif
