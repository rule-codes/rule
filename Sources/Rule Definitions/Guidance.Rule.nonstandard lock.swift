#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `nonstandard lock`: Self {
            Self(
                "nonstandard lock",
                statement: "a kept lock that owns its value is the standard library's `Mutex`.",
                reason: "Store `Mutex<Value>` here; write `Lock<Value>` only in a package that must build on Embedded.",
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "bare lock",
                        "this lock owns no value, so the compiler checks nothing that crosses it. Put the state it guards inside the "
                            + "standard library's `Mutex<Value>` (`Lock<Value>` only in a package that must build on Embedded) and store "
                            + "that."
                    ),
                    .init(
                        "recursive lock",
                        "this lock is recursive, so its holder can take it again and a nested write is lost. `Mutex` cannot be taken twice by "
                            + "its holder: take the lock once and pass the value on, or make the value with no lock held."
                    ),
                    .init(
                        "box",
                        "this generic class only boxes a lock. A lock that several owners share sits inside the class they share: "
                            + "store `Mutex<Value>` in that class and remove this one."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "a kept async mutex, Foundation lock, recursive lock or one-permit dispatch semaphore, and a generic class that "
                        + "only boxes a lock; `Mutex`, `Lock`, locals and, in a fork, a lock or box class the upstream declares "
                        + "unchanged and a recursive lock of a type whose upstream type stores one are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "async mutex",
                        at: "Sources/Concurrency Consumer/Cache.swift",
                        "final class Cache { let state: Async.Mutex<State> }"
                    ),
                    .breach(
                        "NSLock",
                        at: "Sources/Concurrency Consumer/Cache.swift",
                        "final class Cache { let lock = NSLock() }"
                    ),
                    .breach(
                        "semaphore as a lock",
                        at: "Sources/Concurrency Consumer/Cache.swift",
                        "final class Cache { let gate = DispatchSemaphore(value: 1) }"
                    ),
                    .breach(
                        "recursive lock",
                        at: "Sources/Concurrency Consumer/Cache.swift",
                        "final class Cache { let lock = NSRecursiveLock() }"
                    ),
                    .breach(
                        "box class",
                        at: "Sources/Concurrency Consumer Test Support/Shared.swift",
                        "final class Shared<Value>: Sendable { let mutex: Mutex<Value> }"
                    ),
                    .passes(
                        "mutex and lock",
                        at: "Sources/Concurrency Consumer/Counter.swift",
                        "final class Counter { let state = Lock(State())\nlet count: Mutex<Int> }\n"
                            + "final class Channel<Element> { let state: Mutex<State> }"
                    ),
                    .breach(
                        "in tests",
                        at: "Tests/Concurrency Consumer Tests/Probe.swift",
                        "final class Probe { let state: Async.Mutex<Int> }"
                    ),
                ]
            )
        }
    }
#endif
