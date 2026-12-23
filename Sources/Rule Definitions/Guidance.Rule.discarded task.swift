#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `discarded task`: Self {
            Self(
                "discarded task",
                statement: "A task is awaited, cancelled or stored by its owner.",
                reason: "A task that nothing awaits, cancels or reports errors from outlives its owner.",
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "discarded",
                        "nothing awaits, cancels or reports errors from this task, and it outlives its owner. Make the work structured "
                            + "(`async let`, a task group), await it, or store the task so its owner cancels it."
                    ),
                    .init(
                        "wake",
                        "a task started in `onCancel:` or a `deinit` outlives its owner and nothing awaits it. Waking cancelled "
                            + "waiters is synchronous: call the wake-up directly, as pool does."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "a `Task` or `Task.immediate` written as a statement or assigned to `_`; a task that is stored, awaited or "
                        + "returned, an executable target, a test support folder and a file outside `Sources/` are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "statement",
                        at: "Sources/Concurrency Consumer/Save.swift",
                        "func f() { Task { await save() } }"
                    ),
                    .breach(
                        "discard assignment",
                        at: "Sources/Concurrency Consumer/Save.swift",
                        "func f() { _ = Task.immediate { await save() } }"
                    ),
                    .passes(
                        "stored",
                        at: "Sources/Concurrency Consumer/Save.swift",
                        "final class C { var saveTask: Task<Void, Never>?\nfunc f() { saveTask = Task { await save() } } }"
                    ),
                    .passes(
                        "awaited",
                        at: "Sources/Concurrency Consumer/Save.swift",
                        "func f() async { let t = Task { await save() }; await t.value }"
                    ),
                    .passes(
                        "executable target",
                        at: Lint.Place(
                            "Sources/Concurrency Tool/Save.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Concurrency Tool/main.swift": "run()"
                            ])
                        ),
                        "func f() { Task { await save() } }"
                    ),
                    .passes(
                        "in tests",
                        at: "Tests/Concurrency Consumer Tests/Save.swift",
                        "func f() { Task { await save() } }"
                    ),
                ]
            )
        }
    }
#endif
