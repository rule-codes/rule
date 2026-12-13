import Lint
internal import SwiftSyntax

internal final class IdiomExistentialParameterFinder: SyntaxVisitor {
    var positions: [AbsolutePosition] = []

    override func visit(_ node: SomeOrAnyTypeSyntax) -> SyntaxVisitorContinueKind {
        let constraint = node.constraint.trimmedDescription
        if node.someOrAnySpecifier.tokenKind == .keyword(.any),
            constraint != "Error", constraint != "Swift.Error", constraint != "Swift::Error",
            !idiomExistentialParameterIsObjectiveCProtocol(constraint),
            !idiomExistentialParameterIsSendableKeyPath(node.constraint)
        {
            positions.append(node.positionAfterSkippingLeadingTrivia)
        }
        return .visitChildren
    }

    override func visit(_ node: FunctionTypeSyntax) -> SyntaxVisitorContinueKind {
        .skipChildren
    }
}
