#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `isolation assumption`: Self {
            Self(
                "isolation assumption",
                statement: "`assumeIsolated` and `@preconcurrency import` each say why they are needed.",
                reason: "`assumeIsolated` crashes at runtime when the caller is not on that executor, and `@preconcurrency import` silences "
                    + "Sendable diagnostics for everything from the module.",
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "assume isolated",
                        "`assumeIsolated` crashes at runtime when the caller is not on that executor. Say why it is: `// "
                            + "swift-linter:disable:next isolation assumption` with a `// REASON:` (for example, \"called only from the "
                            + "store's own isolation\")."
                    ),
                    .init(
                        "preconcurrency import",
                        "`@preconcurrency import` silences Sendable diagnostics for everything from the module. Say which declarations "
                            + "need it and link the issue in that module that will remove it: `// swift-linter:disable:next isolation "
                            + "assumption` with a `// REASON:`."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "each call of `assumeIsolated` and each `@preconcurrency import` in `Sources/`; a test support folder and a "
                        + "file outside `Sources/` are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "main actor",
                        at: "Sources/Concurrency Consumer/Model.swift",
                        "func f() { MainActor.assumeIsolated { model.x = 1 } }"
                    ),
                    .breach(
                        "preconcurrency import",
                        at: "Sources/Concurrency Consumer/Map.swift",
                        "@preconcurrency import MapKit"
                    ),
                    .passes(
                        "in tests",
                        at: "Tests/Concurrency Consumer Tests/Model.swift",
                        "func f() { MainActor.assumeIsolated { model.x = 1 } }"
                    ),
                ]
            )
        }
    }
#endif
