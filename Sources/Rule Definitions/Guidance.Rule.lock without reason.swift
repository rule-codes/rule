#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `lock without reason`: Self {
            Self(
                "lock without reason",
                statement: "a lock that stays carries its reason at its declaration.",
                reason: "First see whether an actor, an atomic or single ownership removes it. If the lock stays, write a "
                    + "`// SAFETY:` comment directly above it that says why a lock and why this one.",
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "each stored or local lock, a one-permit semaphore included; one with a `// SAFETY:` comment above it and a "
                        + "computed property are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "mutex",
                        at: "Sources/Concurrency Consumer/Counter.swift",
                        "final class Counter { let count = Mutex(0) }"
                    ),
                    .breach(
                        "kernel mutex",
                        at: "Sources/Concurrency Consumer/Spin.swift",
                        count: 2,
                        "struct Spin { let mutex: Kernel.Thread.Mutex\nlet condition: Kernel.Thread.Condition }"
                    ),
                    .breach(
                        "one permit semaphore",
                        at: "Sources/Concurrency Consumer/Gate.swift",
                        "final class Gate { let turn = Async.Semaphore(capacity: 1)\nlet many = Async.Semaphore(capacity: 4) }"
                    ),
                    .passes(
                        "other type named Lock",
                        at: "Sources/Concurrency Consumer/Signature.swift",
                        "struct Signature { var lock: Lock?\nlet field = Lock(action: .include) }"
                    ),
                    .breach(
                        "local",
                        at: "Sources/Concurrency Consumer/Local.swift",
                        "func f() { let count = Mutex(0) }"
                    ),
                    .passes(
                        "computed",
                        at: "Sources/Concurrency Consumer/Computed.swift",
                        "struct S { var lock: Mutex<Int> { fatalError() } }\nactor A { var n = 0 }"
                    ),
                    .breach(
                        "in test support",
                        at: "Sources/Concurrency Consumer Test Support/Probe.swift",
                        "final class Probe { let count = Mutex(0) }"
                    ),
                    .passes(
                        "stated",
                        at: "Sources/Concurrency Consumer/Counter.swift",
                        "final class Counter {\n    // SAFETY: guards only the count, which every thread increments.\n    let count = "
                            + "Mutex(0)\n}"
                    ),
                    .breach(
                        "in tests",
                        at: "Tests/Concurrency Consumer Tests/Probe.swift",
                        "final class Probe { let count = Mutex(0) }"
                    ),
                ]
            )
        }
    }
#endif
