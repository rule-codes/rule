public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `parameter position` = Lint.Rule(
        id: "parameter position",
        default: .warning,
        controls: [
            .init(
                id: "parameter position nonclosure after closure",
                source: "func perform(body: () -> Void, count: Int) {}",
                path: "Sources/Closure Core/ClosureThenValue.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "parameter position trailing closure",
                source: "func perform(count: Int, body: () -> Void) {}",
                path: "Sources/Closure Core/ValueThenClosure.swift",
                expectation: .clean
            ),
            .init(
                id: "parameter position trailing closures",
                source: "func perform(count: Int, body: () -> Void, completion: () -> Void) {}",
                path: "Sources/Closure Core/TrailingClosures.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            closureParameterRecords(
                in: source,
                severity: severity,
                identifier: "parameter position",
                message: closureParameterPositionMessage,
                positions: closureParameterPositionPositions
            )
        }
    )
}

@usableFromInline
internal let closureParameterPositionMessage: Swift::String =
    "[parameter position] [API-IMPL-012]: closure parameters MUST occupy the "
    + "final positions of the signature. A non-closure parameter MUST NOT appear "
    + "after a closure parameter — moves the trailing-closure call site. Reorder "
    + "non-closure parameters before all closure parameters; typed-throws thunks "
    + "(`() throws(E) -> T`) count as closures per [IMPL-092]."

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
