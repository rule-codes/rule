#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `unlabeled lifecycle closure` = Lint.Rule(.`unlabeled lifecycle closure`) { source in
            let witness = Closure.Witness(in: source.tree)
            return closureParameterSites(
                in: source.tree,
                passing: witness.holds,
                positions: closureMultipleLifecyclePositions
            )
        }
    }

    private func closureMultipleLifecyclePositions(_ parameters: FunctionParameterListSyntax) -> [AbsolutePosition] {
        var positions: [AbsolutePosition] = []
        var closureCount = 0
        for parameter in parameters {
            guard isClosureType(parameter.type) else { continue }
            closureCount += 1
            if closureCount >= 2, parameter.firstName.tokenKind == .wildcard {
                positions.append(parameter.firstName.positionAfterSkippingLeadingTrivia)
            }
        }
        return positions
    }
#endif
