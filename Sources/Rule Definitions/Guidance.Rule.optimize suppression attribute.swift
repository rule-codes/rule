#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `optimize suppression attribute`: Self {
            Self(
                "optimize suppression attribute",
                statement: "optimization-suppression attribute (`@_optimize(none)`, `@_optimize(size)`, or "
                    + "`@_semantics(\"optimize.no.*\")`) used as a crash-workaround.",
                reason: "The attribute masks a SIL-optimizer scalability bug AND is itself a teardown-miscompile risk in "
                    + "`-O` modules (compiler-bug catalog §A19). Remove the workaround attribute. If it must stay, apply "
                    + "`// swift-linter:disable:next optimize suppression attribute` with a `// REASON: <dossier / "
                    + "catalog-§ citation>` continuation.",
                basis: .judgement("ISSUE-008"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "each `@_optimize(none)`, `@_optimize(size)` and `@_semantics(\"optimize.no.…\")` attribute; the same "
                        + "words in a string are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "optimize none",
                        at: "Sources/Platform Core/SuppressedOptimization.swift",
                        "@_optimize(none) func run() {}"
                    ),
                    .passes(
                        "inline never",
                        at: "Sources/Platform Core/InlineControl.swift",
                        "@inline(never) func run() {}"
                    ),
                    .passes(
                        "string boundary",
                        at: "Tests/Platform Tests/OptimizationExample.swift",
                        #"let example = "@_optimize(none) func run() {}""#
                    ),
                ]
            )
        }
    }
#endif
