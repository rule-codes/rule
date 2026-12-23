#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `lifecycle order`: Self {
            Self(
                "lifecycle order",
                statement: "closure parameters MUST follow lifecycle order setup → body → completion / teardown.",
                reason: "A closure parameter of a later tier (a setup-tier label like `setup:`/`prepare:`; a body-tier label "
                    + "like `body:`/`perform:` or the unlabelled `_`; a completion-tier label like `completion:`, "
                    + "`onError:`, `cleanup:`, `teardown:`, `finalize:`) appears BEFORE a parameter of an earlier tier — "
                    + "reorder so setup precedes body precedes completion.",
                basis: .judgement("API-IMPL-013"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "the closure parameters of a function or initializer, their tier read from the label or the name; a "
                        + "closure with an unknown name is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "completion before body",
                        at: "Sources/Closure Core/CompletionBeforeBody.swift",
                        "func perform(completion: () -> Void, body: () -> Void) {}"
                    ),
                    .passes(
                        "canonical",
                        at: "Sources/Closure Core/CanonicalLifecycle.swift",
                        "func perform(setup: () -> Void, body: () -> Void, completion: () -> Void) {}"
                    ),
                    .passes(
                        "other labels",
                        at: "Sources/Closure Core/OtherClosures.swift",
                        "func perform(first: () -> Void, second: () -> Void) {}"
                    ),
                ]
            )
        }
    }
#endif
