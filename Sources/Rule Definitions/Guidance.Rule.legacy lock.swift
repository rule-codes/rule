#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `legacy lock`: Self {
            Self(
                "legacy lock",
                statement: "a bare lock guards code, not data, so the compiler checks nothing and the type needs `@unchecked Sendable`.",
                reason: "Put the state inside `Lock<Value>` (or the standard library's `Mutex`) so the lock owns it and checks what "
                    + "crosses it, or make the type an actor.",
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "void lock",
                        "a `Mutex<Void>` or `Lock<Void>` beside a stored `var` is a bare lock: it guards code, not data. Move the "
                            + "`var` into the lock's value (`Lock<State>`, `Mutex<State>`), or make the type an actor."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "in `Sources/`, a Foundation or C lock made or typed, a one-permit dispatch semaphore, a `Mutex<Void>` or "
                        + "`Lock<Void>` beside a stored `var`, and a serial queue used with `sync`; a test support folder is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "NSLock",
                        at: "Sources/Concurrency Consumer/Cache.swift",
                        "final class Cache { let lock = NSLock() }"
                    ),
                    .breach(
                        "unfair lock",
                        at: "Sources/Concurrency Consumer/Unfair.swift",
                        "func f() { var l = os_unfair_lock() }"
                    ),
                    .breach(
                        "void mutex beside a var",
                        at: "Sources/Concurrency Consumer/Counter.swift",
                        "final class Counter { let m = Mutex<Void>(())\nvar count = 0 }"
                    ),
                    .passes(
                        "owning lock",
                        at: "Sources/Concurrency Consumer/Counter.swift",
                        "final class Counter { let state = Lock(State())\nlet m = Mutex(0) }\nactor A { var n = 0 }"
                    ),
                    .passes(
                        "in tests",
                        at: "Tests/Concurrency Consumer Tests/Probe.swift",
                        "final class Probe { let lock = NSLock() }"
                    ),
                ]
            )
        }
    }
#endif
