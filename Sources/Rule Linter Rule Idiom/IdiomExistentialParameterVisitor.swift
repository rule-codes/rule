#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal func idiomExistentialParameterSites(_ source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
        var sites: [Lint.Rule.Site] = []
        for node in Lint.Syntax.collect(FunctionParameterSyntax.self, in: source.tree) {
            guard !Idiom.Witness.matches(node, index: source.index), !idiomExistentialParameterIsIsolated(node.type) else {
                continue
            }
            let topLevel = idiomExistentialParameterUnwrapped(node.type).is(SomeOrAnyTypeSyntax.self)
            for position in idiomExistentialParameterPositions(in: node.type)
            where !idiomExistentialParameterPinsPack(node.type) {
                sites.append(topLevel ? Lint.Rule.Site(at: position) : Lint.Rule.Site(at: position, case: "nested"))
            }
        }
        return sites
    }

    internal func idiomExistentialParameterPinsPack(_ type: TypeSyntax) -> Bool {
        guard let expansion = type.as(PackExpansionTypeSyntax.self),
            let existential = expansion.repetitionPattern.as(SomeOrAnyTypeSyntax.self),
            existential.someOrAnySpecifier.tokenKind == .keyword(.any)
        else {
            return false
        }
        let clause =
            existential.constraint.as(IdentifierTypeSyntax.self)?.genericArgumentClause
            ?? existential.constraint.as(MemberTypeSyntax.self)?.genericArgumentClause
        guard let arguments = clause?.arguments else { return false }
        let expanded = arguments.filter { argument in
            argument.argument.tokens(viewMode: .sourceAccurate).contains { $0.tokenKind == .keyword(.each) }
        }
        return !expanded.isEmpty && expanded.count < arguments.count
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
#endif
