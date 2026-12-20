public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `namespace adoption typealias` = Lint.Rule(
        id: "namespace adoption typealias",
        default: .note,
        controls: [
            .init(
                id: "namespace adoption typealias module selector",
                source: "public typealias Span = Swift::Span",
                path: "Sources/Naming Core/Span.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "namespace adoption typealias module selector in tests",
                source: "public typealias Span = Swift::Span",
                path: "Tests/Naming Core Tests/Span.swift",
                expectation: .clean
            ),
            .init(
                id: "namespace adoption typealias same leaf",
                source: "public typealias Event = Kernel.Event",
                path: "Sources/Naming Core/SameLeaf.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "namespace adoption typealias different leaf",
                source: "public typealias SourceLocation = Text.Location",
                path: "Sources/Naming Core/DifferentLeaf.swift",
                expectation: .clean
            ),
            .init(
                id: "namespace adoption typealias conforming context",
                source: "extension Tagged: Collection { public typealias Index = Underlying.Index }",
                path: "Sources/Naming Core/ConformingContext.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if source.file.name.path.split(separator: "/", omittingEmptySubsequences: true).dropLast().contains("Tests") {
                return []
            }
            return Lint.Syntax.collect(TypeAliasDeclSyntax.self, in: source.tree, where: namingIsNamespaceAdoption)
                .map { node in
                    Lint.Scope.record(
                        at: node.typealiasKeyword,
                        in: source,
                        severity: severity,
                        identifier: "namespace adoption typealias",
                        message: namingNamespaceAdoptionMessage
                    )
                }
        }
    )
}

private let namingNamespaceAdoptionMessage: Swift::String =
    "[namespace adoption typealias] [API-NAME-004a]: same-leaf typealias is "
    + "the namespace-adoption shape. Confirm the higher-layer namespace "
    + "declares ≥ 5 sibling types / extensions / methods on the adopted "
    + "concept — otherwise this is a rename bridge per [API-NAME-004]. "
    + "The alias also bridges the foreign namespace into the local one [PLAT-ARCH-018]: a type "
    + "declared at `<local>.<aliased>.<NewName>` lands in the foreign module, where an existing "
    + "type at the same path conflicts silently; check the foreign module before nesting there. "
    + "Surfaced as a non-counting review prompt. (The parameterized-adoption idiom — a "
    + "generic typealias forwarding its parameter(s) while binding the "
    + "enclosing Self-type into the underlying generic — does not fire.)"

private func namingQualifiedAliasTarget(
    _ type: TypeSyntax
) -> (leaf: Swift::String, arguments: GenericArgumentClauseSyntax?)? {
    if let member = type.as(MemberTypeSyntax.self) {
        return (member.name.text, member.genericArgumentClause)
    }
    if let identifier = type.as(IdentifierTypeSyntax.self), identifier.moduleSelector != nil {
        return (identifier.name.text, identifier.genericArgumentClause)
    }
    return nil
}

private func namingIsParameterizedAdoption(
    _ node: TypeAliasDeclSyntax,
    arguments: GenericArgumentClauseSyntax?
) -> Swift::Bool {
    guard let lhsParameters = node.genericParameterClause?.parameters,
        !lhsParameters.isEmpty
    else { return false }
    guard let rhsArguments = arguments?.arguments,
        !rhsArguments.isEmpty
    else { return false }

    var lhsParameterNames: Swift::Set<Swift::String> = []
    for parameter in lhsParameters { lhsParameterNames.insert(parameter.name.text) }

    var forwardsAParameter = false
    var bindsAnExtraArgument = false
    for argument in rhsArguments {
        if let identifier = argument.argument.as(IdentifierTypeSyntax.self),
            identifier.genericArgumentClause == nil,
            lhsParameterNames.contains(identifier.name.text)
        {
            forwardsAParameter = true
        } else {
            bindsAnExtraArgument = true
        }
    }
    return forwardsAParameter && bindsAnExtraArgument
}

private func namingIsNamespaceAdoption(_ node: TypeAliasDeclSyntax) -> Swift::Bool {
    guard let target = namingQualifiedAliasTarget(node.initializer.value), target.leaf == node.name.text else {
        return false
    }
    return !Naming.isInsideConformingContext(Syntax(node))
        && !namingIsParameterizedAdoption(node, arguments: target.arguments)
}
