#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `detached task`: Self {
            Self(
                "detached task",
                statement: "`Task.detached` drops the caller's priority, task-local values and isolation, and nothing awaits or "
                    + "cancels it.",
                reason: "Mark work that leaves the caller's actor `@concurrent`, run blocking work on a thread made for it "
                    + "(`Thread.Pool.shared.run`), and keep work that belongs to the caller structured (`async let`, a "
                    + "task group).",
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "each `Task.detached` in `Sources/`; one that only yields and whose `.value` is awaited at once, a test "
                        + "support folder and a file outside `Sources/` are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "in sources",
                        at: "Sources/Concurrency Consumer/Work.swift",
                        "func f() { Task.detached { await work() } }"
                    ),
                    .passes(
                        "concurrent function",
                        at: "Sources/Concurrency Consumer/Work.swift",
                        "@concurrent func work() async {}\nfunc f() async { async let x = work(); await x }"
                    ),
                    .passes(
                        "awaited yield",
                        at: "Sources/Concurrency Consumer/Work.swift",
                        "func f() async { await Task.detached(priority: .background) { await Task.yield() }.value }"
                    ),
                    .passes(
                        "in tests",
                        at: "Tests/Concurrency Consumer Tests/Work.swift",
                        "func f() { Task.detached { await work() } }"
                    ),
                ]
            )
        }
    }
#endif
