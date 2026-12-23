#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `retained self in task loop`: Self {
            Self(
                "retained self in task loop",
                statement: "this strong `self` lives as long as the loop after it, which for a stream is forever: the object "
                    + "never deinitialises and its `deinit` never cancels the task, so `[weak self]` does nothing.",
                reason: "Rebind `self` inside the loop body (`for await value in stream { guard let self else { return } … "
                    + "}`).",
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a task's closure that captures `[weak self]` and rebinds `self` strongly before a loop; a rebinding inside "
                        + "the loop body is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "guard before loop",
                        at: "Sources/Concurrency Consumer/Subscription.swift",
                        "func f() { task = Task { [weak self] in\nguard let self else { return }\n"
                            + "for await value in stream { self.apply(value) } } }"
                    ),
                    .passes(
                        "rebinding per iteration",
                        at: "Sources/Concurrency Consumer/Subscription.swift",
                        "func f() { task = Task { [weak self] in\n"
                            + "for await value in stream { guard let self else { return }; self.apply(value) } } }"
                    ),
                ]
            )
        }
    }
#endif
