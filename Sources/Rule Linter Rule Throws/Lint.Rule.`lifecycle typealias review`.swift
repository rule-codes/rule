public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `lifecycle typealias review` = Lint.Rule(
        id: "lifecycle typealias review",
        default: .note,
        controls: [
            .init(
                id: "lifecycle typealias review shared lifecycle error",
                source: "typealias Error = Async.Lifecycle.Error",
                path: "Sources/Throws Consumer/SharedLifecycleError.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "lifecycle typealias review domain error",
                source: "typealias Error = Async.Parse.Error",
                path: "Sources/Throws Consumer/DomainError.swift",
                expectation: .clean
            ),
            .init(
                id: "lifecycle typealias review nonerror alias",
                source: "typealias Failure = Async.Lifecycle.Error",
                path: "Sources/Throws Consumer/FailureAlias.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            Lint.Syntax.collect(
                TypeAliasDeclSyntax.self,
                in: source.tree,
                where: { node in
                    node.name.text == "Error"
                        && lifecycleIsLifecycleErrorMemberType(node.initializer.value)
                }
            )
            .map { node in
                Lint.Scope.record(
                    at: node.name,
                    in: source,
                    severity: severity,
                    identifier: "lifecycle typealias review",
                    message: throwsLifecycleTypealiasReviewMessage
                )
            }
        }
    )
}

@usableFromInline
internal let throwsLifecycleTypealiasReviewMessage: Swift::String =
    "[lifecycle typealias review] [API-ERR-008]: typealias `Error = "
    + "<Domain>.Lifecycle.Error` adopts a SHARED lifecycle-error type. "
    + "Confirm the primitive actually produces EVERY case of the "
    + "lifecycle type."

private func lifecycleIsLifecycleErrorMemberType(_ type: TypeSyntax) -> Swift::Bool {
    guard let member = type.as(MemberTypeSyntax.self) else { return false }
    guard member.name.text == "Error" else { return false }
    guard let parent = member.baseType.as(MemberTypeSyntax.self) else {
        if let base = member.baseType.as(IdentifierTypeSyntax.self),
            base.name.text == "Lifecycle"
        {
            return true
        }
        return false
    }
    return parent.name.text == "Lifecycle"
}
