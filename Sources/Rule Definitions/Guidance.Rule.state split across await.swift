#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `state split across await`: Self {
            Self(
                "state split across await",
                statement: "this acts on actor state read before an `await`; another call may have changed it while this one "
                    + "was suspended.",
                reason: "Do the read, check and write in one synchronous step, or read the state again after the `await`.",
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a function of an actor, or with an `isolated` parameter, that writes state it last read before an `await`; "
                        + "closures and nested functions are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "stale write",
                        at: "Sources/Concurrency Consumer/Counter.swift",
                        "actor Counter { var count = 0\nfunc step() async { let n = count; await work(); count = n + 1 } }"
                    ),
                    .passes(
                        "write before",
                        at: "Sources/Concurrency Consumer/Counter.swift",
                        "actor Counter { var count = 0\nfunc step() async { count += 1; await work() } }"
                    ),
                    .passes(
                        "read after",
                        at: "Sources/Concurrency Consumer/Counter.swift",
                        "actor Counter { var count = 0\nfunc step() async { await work(); let n = count; count = n + 1 } }"
                    ),
                ]
            )
        }
    }
#endif
