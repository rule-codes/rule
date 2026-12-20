internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

internal func idiomExistentialParameterRecords(
    _ source: borrowing Lint.Source.Parsed,
    _ severity: Diagnostic.Severity
) -> [Diagnostic.Record] {
    var matches: [Diagnostic.Record] = []
    for node in Lint.Syntax.collect(FunctionParameterSyntax.self, in: source.tree) {
        guard !Idiom.Witness.matches(node, index: source.index), !idiomExistentialParameterIsIsolated(node.type) else {
            continue
        }
        let topLevel = idiomExistentialParameterUnwrapped(node.type).is(SomeOrAnyTypeSyntax.self)
        for position in idiomExistentialParameterPositions(in: node.type) {
            matches.append(
                source.record(
                    at: position,
                    severity: severity,
                    identifier: "existential parameter",
                    message: topLevel ? idiomExistentialParameterMessage : idiomExistentialParameterNestedMessage
                )
            )
        }
    }
    return matches
}

internal func idiomExistentialParameterPositions(in type: TypeSyntax) -> [AbsolutePosition] {
    var positions: [AbsolutePosition] = []
    Lint.Syntax.walk(in: type) { node in
        if node.is(FunctionTypeSyntax.self) { return .skipChildren }
        if let node = node.as(SomeOrAnyTypeSyntax.self) {
            let constraint = node.constraint.trimmedDescription
            if node.someOrAnySpecifier.tokenKind == .keyword(.any),
                constraint != "Error", constraint != "Swift.Error", constraint != "Swift::Error",
                !idiomExistentialParameterIsObjectiveCProtocol(constraint),
                !idiomExistentialParameterIsSendableKeyPath(node.constraint)
            {
                positions.append(node.positionAfterSkippingLeadingTrivia)
            }
        }
        return .visitChildren
    }
    return positions
}
