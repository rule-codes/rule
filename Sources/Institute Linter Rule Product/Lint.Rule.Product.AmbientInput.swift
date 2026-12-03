public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// E1: time, identifiers and randomness are inputs to everything in a product's root. In a root's targets that
    /// ship (not a leaf's, not tests): no `Date()`, `Date.now`, `UUID()`, `ContinuousClock()`, `SuspendingClock()`,
    /// `ContinuousClock.now`, `SuspendingClock.now`, `Date(timeIntervalSinceNow:)`, `SystemRandomNumberGenerator`, or
    /// `.random(…)`, `.randomElement()`, `.shuffled()` or `.shuffle()` without a generator.
    public static let `ambient input` = Lint.Rule(
        id: "ambient input",
        default: .warning,
        controls: [
            .init(
                id: "ambient input date and uuid",
                source: "func session() -> Session { Session(id: UUID(), opened: Date()) }",
                path: "Sources/Census Store/Store+session.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "ambient input random without generator",
                source: "let token = UInt64.random(in: 0...UInt64.max)\nlet now = Date.now",
                path: "Sources/Census/Token.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "ambient input other draws",
                source: "let coin = Bool.random()\nlet pick = options.randomElement()\nlet order = options.shuffled()\n"
                    + "let id = UUID.init()\nlet later = Date(timeIntervalSinceNow: 60)",
                path: "Sources/Census/Draw.swift",
                expectation: .findings(5)
            ),
            .init(
                id: "ambient input clock read",
                source: "let start = ContinuousClock.now\nlet wake = SuspendingClock.Instant.now",
                path: "Sources/Census Store/Store+timing.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "ambient input taken as parameters",
                source: "func session(id: UUID, at date: Date, using generator: inout some RandomNumberGenerator) "
                    + "-> Session {\n    Session(id: id, opened: date, salt: .random(in: 0...9, using: &generator))\n}",
                path: "Sources/Census Store/Store+session.swift",
                expectation: .clean
            ),
            .init(
                id: "ambient input in a leaf",
                source: "let now = Date()",
                path: "census-server/Sources/Census Server/Server.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Rule.productObservation(source, severity: severity, identifier: "ambient input") { place in
                guard place.shippedRoot else { return nil }
                let visitor = ProductAmbientInputVisitor(viewMode: .sourceAccurate)
                visitor.walk(source.tree)
                return visitor.found.map { found in
                    (
                        found.position,
                        "[ambient input] [E1]: time, identifiers and randomness are inputs to everything in a root. "
                            + "`\(found.text)` in `\(place.target)` makes its own; take it as a parameter, or as a "
                            + "closure handed in at composition."
                    )
                }
            }
        }
    )
}
