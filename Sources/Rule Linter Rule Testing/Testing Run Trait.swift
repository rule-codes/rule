internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

internal enum `Testing Run Trait` {
}

extension `Testing Run Trait` {
    private static let ambient: Swift::Set<Swift::String> = [
        "ProcessInfo", "getenv", "Environment", "environment", "_isDebugAssertConfiguration",
    ]

    static func found(in tree: some SyntaxProtocol) -> [(position: AbsolutePosition, message: Swift::String)] {
        var found: [(position: AbsolutePosition, message: Swift::String)] = []
        let switches = switches(in: tree)
        Lint.Syntax.walk(in: tree) { node in
            if let attribute = node.as(AttributeSyntax.self) {
                let name = attribute.attributeName.trimmedDescription
                if ["Test", "Suite", "Testing.Test", "Testing.Suite"].contains(name) {
                    found += traits(of: attribute, switches: switches)
                }
                return .skipChildren
            }
            if let condition = node.as(IfConfigDeclSyntax.self), let mode = mode(of: condition) {
                found.append(
                    (
                        mode.positionAfterSkippingLeadingTrivia,
                        "[test run trait]: the build mode decides whether these tests run, so one of the two builds "
                            + "never sees them. A test runs in every build; an allocation count belongs in "
                            + "`Tests/Allocations`."
                    )
                )
            }
            return .visitChildren
        }
        return found
    }

    private static func traits(
        of attribute: AttributeSyntax,
        switches: Swift::Set<Swift::String>
    ) -> [(position: AbsolutePosition, message: Swift::String)] {
        guard case .argumentList(let arguments) = attribute.arguments else { return [] }
        return arguments.compactMap { argument in
            guard argument.label == nil, let trait = trait(argument.expression) else { return nil }
            let position = argument.positionAfterSkippingLeadingTrivia
            switch trait.name {
            case "timeLimit":
                return (
                    position,
                    "[test run trait]: `.timeLimit` counts whole minutes of wall time and hides a slow test. The run's "
                        + "own limits stop a test that hangs. Remove it."
                )

            case "serialized":
                return (
                    position,
                    "[test run trait]: `.serialized` hides state that tests share. Give each test its own value, and "
                        + "remove it."
                )

            case "enabled", "disabled":
                guard names(in: argument).contains(where: { ambient.contains($0) || switches.contains($0) }) else { return nil }
                return (
                    position,
                    "[test run trait]: the environment decides whether this test runs, so a run that skips it still "
                        + "passes. A test on a real system goes in the owner's live test target; every other test "
                        + "always runs."
                )

            default:
                return nil
            }
        }
    }

    static func trait(_ expression: ExprSyntax) -> (name: Swift::String, call: FunctionCallExprSyntax?)? {
        let call = expression.as(FunctionCallExprSyntax.self)
        guard let member = (call?.calledExpression ?? expression).as(MemberAccessExprSyntax.self) else { return nil }
        return (member.declName.baseName.text, call)
    }

    private static func names(in node: some SyntaxProtocol) -> Swift::Set<Swift::String> {
        Swift::Set(
            node.tokens(viewMode: .sourceAccurate).compactMap { token in
                guard case .identifier(let text) = token.tokenKind else { return nil }
                return Lint.Syntax.Identifier.unescaped(text)
            }
        )
    }

    private static func switches(in tree: some SyntaxProtocol) -> Swift::Set<Swift::String> {
        var declared: [(name: Swift::String, names: Swift::Set<Swift::String>)] = []
        Lint.Syntax.walk(in: tree) { node in
            if let binding = node.as(PatternBindingSyntax.self), let pattern = binding.pattern.as(IdentifierPatternSyntax.self) {
                declared.append((Lint.Syntax.Identifier.unescaped(pattern.identifier.text), names(in: binding)))
            } else if let function = node.as(FunctionDeclSyntax.self), let body = function.body,
                !testingHasAttribute(function.attributes, named: "Test")
            {
                declared.append((Lint.Syntax.Identifier.unescaped(function.name.text), names(in: body)))
            }
            return .visitChildren
        }
        return Swift::Set(declared.filter { !$0.names.isDisjoint(with: ambient) }.map(\.name))
    }

    private static func mode(of node: IfConfigDeclSyntax) -> Syntax? {
        guard
            Lint.Syntax.contains(
                AttributeSyntax.self,
                in: node,
                where: { attribute in
                    ["Test", "Suite"].contains(attribute.attributeName.trimmedDescription)
                }
            )
        else { return nil }
        for clause in node.clauses {
            guard let condition = clause.condition else { continue }
            if names(in: condition).contains("DEBUG") { return Syntax(condition) }
        }
        return nil
    }
}
