public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `variable named impl` = Lint.Rule(
        id: "variable named impl",
        default: .warning,
        controls: [
            .init(
                id: "variable named impl binding",
                source: "let impl = make()",
                path: "Sources/Naming Core/ImplBinding.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "variable named impl long name",
                source: "let implementation = make()",
                path: "Sources/Naming Core/ImplementationBinding.swift",
                expectation: .clean
            ),
            .init(
                id: "variable named impl parameter",
                source: "func use(impl: Int) -> Int { impl }",
                path: "Sources/Naming Core/ImplParameter.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            namingImplRecords(source, severity)
        }
    )
}

private let namingImplMessage: Swift::String =
    "[variable named impl] [API-NAME-012]: do not bind a local as `impl` "
    + "or `_impl` — it hides the type's identity. Use the type's own name lowercased "
    + "(e.g., `let actor = IO.Blocking.Actor(...)`, `let resolver = Manifest.Resolver(...)`) "
    + "so each read site reveals what the binding actually holds."

internal func namingImplRecords(
    _ source: borrowing Lint.Source.Parsed,
    _ severity: Diagnostic.Severity
) -> [Diagnostic.Record] {
    Lint.Syntax.collect(VariableDeclSyntax.self, in: source.tree).flatMap { node in
        node.bindings.compactMap { binding in
            guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self),
                pattern.identifier.text == "impl" || pattern.identifier.text == "_impl"
            else { return nil }
            return source.record(
                at: pattern.identifier.positionAfterSkippingLeadingTrivia,
                severity: severity,
                identifier: "variable named impl",
                message: namingImplMessage
            )
        }
    }
}
