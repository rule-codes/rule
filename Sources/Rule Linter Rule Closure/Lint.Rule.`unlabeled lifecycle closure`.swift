public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `unlabeled lifecycle closure` = Lint.Rule(
        id: "unlabeled lifecycle closure",
        default: .warning,
        controls: [
            .init(
                id: "unlabeled lifecycle closure secondary",
                source: "func perform(_ body: () -> Void, _ completion: () -> Void) {}",
                path: "Sources/Closure Core/UnlabeledSecondary.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unlabeled lifecycle closure labelled secondary",
                source: "func perform(_ body: () -> Void, completion: () -> Void) {}",
                path: "Sources/Closure Core/LabelledSecondary.swift",
                expectation: .clean
            ),
            .init(
                id: "unlabeled lifecycle closure single",
                source: "func perform(_ body: () -> Void) {}",
                path: "Sources/Closure Core/SingleClosure.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            closureParameterRecords(
                in: source,
                severity: severity,
                identifier: "unlabeled lifecycle closure",
                message: closureMultipleLifecycleMessage,
                positions: closureMultipleLifecyclePositions
            )
        }
    )
}

@usableFromInline
internal let closureMultipleLifecycleMessage: Swift::String =
    "[unlabeled lifecycle closure] [API-IMPL-013]: signatures with two or more closure "
    + "parameters MUST label every closure after the primary body closure. The "
    + "secondary closure label names the closure's *role* (`completion:`, "
    + "`onError:`, `progress:`) — not its type. Per [API-NAME-002], roles over "
    + "types. Lifecycle order is setup → body → completion / teardown."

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
