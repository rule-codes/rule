#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `task sleep`: Self {
            Self(
                "task sleep",
                statement: "`Task.sleep` and `Thread.sleep` wait on the wall clock, so a test of this code waits too.",
                reason: "Take a `Clock` (a parameter or a dependency) and sleep on it; a test passes a test clock and never sleeps. "
                    + "`Task.yield` hands control to whatever runs next and hopes the awaited work has finished, which depends on the "
                    + "machine.",
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "sleep",
                        "`Task.sleep` and `Thread.sleep` wait on the wall clock, so a test of this code waits too. Take a `Clock` (a "
                            + "parameter or a dependency) and sleep on it; a test passes a test clock and never sleeps."
                    ),
                    .init(
                        "timed wait",
                        "this test waits on the wall clock, so it is slow and still a guess. Pass a test clock and advance it, or "
                            + "await the work's own handle."
                    ),
                    .init(
                        "yield",
                        "`Task.yield` hands control to whatever runs next and hopes the awaited work has finished, which depends on "
                            + "the machine. Await the work's own handle (the task a send returns, a stored task's `.value`), advance an "
                            + "immediate or test clock, or declare the endpoint `nonisolated(nonsending)` so a stub answers without "
                            + "suspending."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "`Task.sleep`, `Thread.sleep` and `Task.yield` in sources and tests, and in tests other waits on the wall "
                        + "clock; live tests and a yield on a preferred executor are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "in sources",
                        at: "Sources/Idiom Consumer/Poll.swift",
                        "func poll() async throws { try await Task.sleep(for: .seconds(2)) }"
                    ),
                    .breach(
                        "thread sleep in sources",
                        at: "Sources/Idiom Consumer/Wait.swift",
                        "func wait() { Thread.sleep(forTimeInterval: 1) }"
                    ),
                    .passes(
                        "on an injected clock",
                        at: "Sources/Idiom Consumer/Poll.swift",
                        "func poll<C: Clock<Duration>>(clock: C) async throws { try await clock.sleep(for: .seconds(2)) }"
                    ),
                    .breach(
                        "in tests",
                        at: "Tests/Idiom Consumer Tests/Poll.swift",
                        "func poll() async throws { try await Task.sleep(for: .seconds(2)) }"
                    ),
                    .breach(
                        "timed waits in tests",
                        at: "Tests/Idiom Consumer Tests/Wait.swift",
                        count: 3,
                        "func wait() async throws { usleep(10); group.wait(timeout: .now()); try await ContinuousClock().sleep(for: "
                            + ".seconds(1)) }"
                    ),
                    .passes(
                        "on a test clock",
                        at: "Tests/Idiom Consumer Tests/Wait Tests.swift",
                        "@Test func waits() async throws { try await clock.sleep(for: .seconds(1)) }"
                    ),
                    .passes(
                        "in an owner's live tests",
                        at: "Tests/Idiom Consumer Live Tests/Wait Tests.swift",
                        "@Test func waits() async throws { try await Task.sleep(for: .seconds(1)) }"
                    ),
                    .breach(
                        "yield in a test",
                        at: "Tests/Idiom Consumer Tests/Store Tests.swift",
                        "@Test func sends() async { store.send(.x); await Task.yield(); #expect(store.x) }"
                    ),
                    .breach(
                        "yield loop in sources",
                        at: "Sources/Idiom Consumer/Settle.swift",
                        "func settle() async { for _ in 0..<10 { await Task.yield() } }"
                    ),
                    .passes(
                        "yield in an async iterator",
                        at: "Sources/Idiom Consumer/Ticks.swift",
                        "struct Ticks: AsyncIteratorProtocol { mutating func next() async -> Int? { await Task.yield(); return 1 } }"
                    ),
                    .passes(
                        "yield in a task with an executor preference",
                        at: "Tests/Idiom Consumer Tests/Pool Tests.swift",
                        "@Test func drains() async { await Task(executorPreference: pool) { for _ in 0..<8 { await Task.yield() } }.value }"
                    ),
                    .passes(
                        "yield in a group task with an executor preference",
                        at: "Tests/Idiom Consumer Tests/Pool Tests.swift",
                        "func fill(_ group: inout TaskGroup<Void>) { group.addTask(executorPreference: pool) { await Task.yield() } }"
                    ),
                    .breach(
                        "yield in a task without an executor preference",
                        at: "Tests/Idiom Consumer Tests/Pool Tests.swift",
                        "@Test func drains() async { await Task { await Task.yield() }.value }"
                    ),
                    .passes(
                        "awaited handle in a test",
                        at: "Tests/Idiom Consumer Tests/Store Tests.swift",
                        "@Test func sends() async { await store.send(.x).value }"
                    ),
                ]
            )
        }
    }
#endif
