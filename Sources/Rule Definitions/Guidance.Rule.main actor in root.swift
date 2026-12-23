#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `main actor in root`: Self {
            Self(
                "main actor in root",
                statement: "a product's root is nonisolated; the shell chooses the isolation (`Store` on the main actor, "
                    + "`StoreActor` for tests and background work).",
                reason: nil,
                basis: .judgement("IS2"),
                fix: nil,
                applies: .shippedTarget,
                check: .detector(
                    sees: "`@MainActor` written in a target of a root; leaves and tests are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "feature",
                        at: "Sources/Census Feature/Survey.swift",
                        count: 2,
                        "@MainActor\npublic struct Survey {}\nextension Survey: @MainActor Equatable {}"
                    ),
                    .breach(
                        "closure",
                        at: "Sources/Census Store/Store.swift",
                        "let run = { @MainActor in }"
                    ),
                    .passes(
                        "nonisolated",
                        at: "Sources/Census Feature/Survey.swift",
                        "public struct Survey {}\nfunc show() async { await MainActor.run { } }"
                    ),
                    .breach(
                        "target named for an app",
                        at: "Sources/Census App/SurveyView.swift",
                        "@MainActor\nstruct SurveyView {}"
                    ),
                    .outside(
                        "app leaf",
                        at: "census-app/Sources/Census SwiftUI/SurveyView.swift",
                        "@MainActor\nstruct SurveyView {}"
                    ),
                ]
            )
        }
    }
#endif
