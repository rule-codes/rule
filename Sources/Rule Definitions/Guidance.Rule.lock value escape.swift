#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `lock value escape`: Self {
            Self(
                "lock value escape",
                statement: "this lock body returns the non-Sendable value the lock protects, so the caller uses it outside the "
                    + "lock: a data race the compiler does not report (swiftlang/swift#81274).",
                reason: "Return a value read from it, or a fresh value; to take the value out, swap it (`let old = s; s = "
                    + "Box(); return old`).",
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "the closure of `withLock` on a lock declared in the same file over a non-Sendable class or an `any` "
                        + "protocol, where it returns its parameter or an alias of it; a value read from the parameter is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "shorthand",
                        at: "Sources/Concurrency Consumer/Leak.swift",
                        "final class Box { var n = 0 }\nfunc leak(_ lock: borrowing Lock<Box>) -> Box { lock.withLock { $0 } }"
                    ),
                    .breach(
                        "alias",
                        at: "Sources/Concurrency Consumer/Leak.swift",
                        "final class Box { var n = 0 }\nstruct S { let state = Mutex<Box>(Box())\n"
                            + "func leak() -> Box { state.withLock { s in let x = s; return x } } }"
                    ),
                    .breach(
                        "other file",
                        at: Lint.Place(
                            "Sources/Concurrency Consumer/Leak.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Concurrency Consumer/Box.swift": "final class Box { var n = 0 }"
                            ])
                        ),
                        "func leak(_ lock: borrowing Lock<Box>) -> Box { lock.withLock { $0 } }"
                    ),
                    .passes(
                        "read",
                        at: "Sources/Concurrency Consumer/Read.swift",
                        "final class Box { var n = 0 }\nfunc read(_ lock: borrowing Lock<Box>) -> Int { lock.withLock { $0.n } }"
                    ),
                    .passes(
                        "swap",
                        at: "Sources/Concurrency Consumer/Swap.swift",
                        "final class Box { var n = 0 }\nfunc swap(_ lock: borrowing Lock<Box>) -> Box "
                            + "{ lock.withLock { s in let old = s; s = Box(); return old } }"
                    ),
                    .passes(
                        "sendable value",
                        at: "Sources/Concurrency Consumer/Get.swift",
                        "final class Box: Sendable { let n = 0 }\nfunc get(_ lock: borrowing Lock<Box>) -> Box { lock.withLock { $0 } }"
                    ),
                ]
            )
        }
    }
#endif
