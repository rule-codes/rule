public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// IS2: a product's root is nonisolated. In a root's targets that ship, and its `Test Support`, no `@MainActor`
    /// on a declaration, an extension, a closure or a conformance. An app leaf's targets (`SwiftUI`, `App`,
    /// `Intents`, hosts) choose the isolation and are not judged. A target of the root named `… App`, `… SwiftUI` or
    /// `… Intents` is judged: only a leaf makes such a target one of an app leaf.
    public static let `main actor in root` = Lint.Rule(
        id: "main actor in root",
        default: .warning,
        controls: [
            .init(
                id: "main actor in root feature",
                source: "@MainActor\npublic struct Survey {}\nextension Survey: @MainActor Equatable {}",
                path: "Sources/Census Feature/Survey.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "main actor in root closure",
                source: "let run = { @MainActor in }",
                path: "Sources/Census Store/Store.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "main actor in root nonisolated",
                source: "public struct Survey {}\nfunc show() async { await MainActor.run { } }",
                path: "Sources/Census Feature/Survey.swift",
                expectation: .clean
            ),
            .init(
                id: "main actor in root target named for an app",
                source: "@MainActor\nstruct SurveyView {}",
                path: "Sources/Census App/SurveyView.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "main actor in root app leaf",
                source: "@MainActor\nstruct SurveyView {}",
                path: "census-app/Sources/Census SwiftUI/SurveyView.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Rule.productObservation(source, severity: severity, identifier: "main actor in root") { place in
                guard place.shippedRoot else { return nil }
                var found: [(position: AbsolutePosition, message: Swift::String)] = []
                for token in source.tree.tokens(viewMode: .sourceAccurate) where token.text == "MainActor" {
                    guard token.previousToken(viewMode: .sourceAccurate)?.tokenKind == .atSign else { continue }
                    found.append(
                        (
                            token.positionAfterSkippingLeadingTrivia,
                            "[main actor in root] [IS2]: a product's root is nonisolated; the shell chooses the "
                                + "isolation (`Store` on the main actor, `StoreActor` for tests and background work). "
                                + "`\(place.target)` writes `@MainActor`; remove it, and let an app leaf's target "
                                + "take the main actor."
                        )
                    )
                }
                return found
            }
        }
    )
}
