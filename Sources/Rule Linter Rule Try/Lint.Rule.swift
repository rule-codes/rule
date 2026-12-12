public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `unchecked try outside tests` = Lint.Rule(
        id: "unchecked try outside tests",
        default: .warning,
        controls: [
            .init(
                id: "unchecked try outside tests source",
                source: "let value = try! load()",
                path: "Sources/Try Consumer/ForcedTry.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unchecked try outside tests propagating",
                source: "let value = try load()",
                path: "Sources/Try Consumer/PropagatingTry.swift",
                expectation: .clean
            ),
            .init(
                id: "unchecked try outside tests test",
                source: "let value = try! load()",
                path: "Tests/Try Consumer Tests/ForcedTry.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let path = source.file.name.path
            guard path.hasPrefix("Sources/") || path.contains("/Sources/") else {
                return []
            }
            return source.records(
                for: TryExprSyntax.self,
                where: { $0.questionOrExclamationMark?.tokenKind == .exclamationMark },
                severity: severity,
                identifier: "unchecked try outside tests",
                message: tryUncheckedOutsideTestsMessage
            )
        }
    )
}

@usableFromInline
internal let tryUncheckedOutsideTestsMessage: Swift::String =
    "[unchecked try outside tests] [SOURCE-UNCHECKED-TRY]: `try!` traps on any "
    + "thrown error; library and executable sources propagate the typed error "
    + "instead. `try!` is admitted only in tests and fixtures."
