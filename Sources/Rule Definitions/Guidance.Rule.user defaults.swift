#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `user defaults`: Self {
            Self(
                "user defaults",
                statement: "An app persists nothing in `UserDefaults` or `@AppStorage`: what it keeps lives in SQLite.",
                reason: nil,
                basis: .judgement("S1"),
                fix: "store the value in a table and read it through the screen's `Observing<…>.State` field; a one-time carry of old "
                    + "defaults is suppressed with its reason.",
                cases: [
                    .init(
                        "stored",
                        "An app persists nothing in `UserDefaults` or `@AppStorage`: what it keeps lives in SQLite. Here: ‹detail›. "
                            + "This rule checks for `UserDefaults` references, `@AppStorage` and `.appStorage` keys in every source file of "
                            + "the app, adapters included (tests are exempt). Everything an app persists lives in SQLite. Fix: store the "
                            + "value in a table and read it through the screen's `Observing<…>.State` field; a one-time carry of old "
                            + "defaults is suppressed with its reason."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "`UserDefaults` references, `@AppStorage` and `.appStorage` in every source file but tests",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "in feature",
                        at: "Controls/FeatureUserDefaults.swift",
                        """
                        @Feature struct Sweep {
                          func remembered() -> Bool { UserDefaults.standard.bool(forKey: "sweep") }
                        }
                        """
                    ),
                    .breach(
                        "in an adapter",
                        at: "Sources/Lookout Platform/Preferences.swift",
                        """
                        extension Preferences {
                          static func defaults() -> Bool { UserDefaults.standard.bool(forKey: "shown") }
                        }
                        """
                    ),
                    .passes(
                        "in a test",
                        at: "Tests/Lookout Tests/Fixture.swift",
                        """
                        struct Fixture {
                          func reset() { UserDefaults.standard.removeObject(forKey: "shown") }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
