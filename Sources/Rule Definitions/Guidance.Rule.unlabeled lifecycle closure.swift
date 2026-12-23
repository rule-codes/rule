#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unlabeled lifecycle closure`: Self {
            Self(
                "unlabeled lifecycle closure",
                statement: "signatures with two or more closure parameters MUST label every closure after the primary body "
                    + "closure.",
                reason: "The secondary closure label names the closure's *role* (`completion:`, `onError:`, `progress:`) — "
                    + "not its type. Per [API-NAME-002], roles over types. Lifecycle order is setup → body → completion / "
                    + "teardown.",
                basis: .judgement("API-IMPL-013"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a closure parameter of a function or initializer after the first closure whose label is `_`, "
                        + "unless the file shows that the member witnesses a requirement of a protocol it declares",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "secondary",
                        at: "Sources/Closure Core/UnlabeledSecondary.swift",
                        "func perform(_ body: () -> Void, _ completion: () -> Void) {}"
                    ),
                    .passes(
                        "labelled secondary",
                        at: "Sources/Closure Core/LabelledSecondary.swift",
                        "func perform(_ body: () -> Void, completion: () -> Void) {}"
                    ),
                    .passes(
                        "single",
                        at: "Sources/Closure Core/SingleClosure.swift",
                        "func perform(_ body: () -> Void) {}"
                    ),
                ]
            )
        }
    }
#endif
