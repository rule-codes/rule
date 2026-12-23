#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `parameter position` = Lint.Rule(.`parameter position`) { source in
            closureParameterSites(in: source.tree, positions: closureParameterPositionPositions)
        }
    }

    internal func isClosureType(_ type: TypeSyntax) -> Swift::Bool {
        var current = closureStrippingWrapperTypes(type)
        while let tuple = current.as(TupleTypeSyntax.self), tuple.elements.count == 1,
            let element = tuple.elements.first
        {
            current = element.type
        }
        return current.is(FunctionTypeSyntax.self)
    }

    private func closureParameterPositionPositions(_ parameters: FunctionParameterListSyntax) -> [AbsolutePosition] {
        var positions: [AbsolutePosition] = []
        var sawClosure = false
        for parameter in parameters {
            let isClosure = isClosureType(parameter.type)
            if sawClosure, !isClosure {
                positions.append(parameter.firstName.positionAfterSkippingLeadingTrivia)
            }
            if isClosure {
                sawClosure = true
            }
        }
        return positions
    }
#endif
