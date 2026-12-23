#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Concurrency

    extension `Lint.Rule Tests` {
        @Suite struct `discarded task Tests` {
            static func findings(
                _ source: Swift::String,
                file: Swift::String = "Sources/Consumer/File.swift",
                files: [Swift::String: Swift::String] = [:]
            ) -> Swift::Int {
                `Lint.Rule Tests`.findings(Lint.Rule.`discarded task`, source, file: file, files: files)
            }

            @Test func `a task whose value is discarded is a finding`() {
                #expect(Self.findings("func f() { Task { await save() } }") == 1)
                #expect(Self.findings("func f() { Task(priority: .low) { await save() }; log() }") == 1)
                #expect(Self.findings("func f() { Task.immediate { await save() } }") == 1)
                #expect(Self.findings("func f() { _ = Task { await save() } }") == 1)
                #expect(Self.findings("final class C { deinit { Task { await wake() } } }") == 1)
                #expect(
                    Self.findings(
                        "func f() async { await withTaskCancellationHandler { await run() } onCancel: { Task { await wake() } } }"
                    ) == 1
                )
                #expect(
                    Self.findings("func f() async { await withTaskCancellationHandler(operation: { }, onCancel: { Task { await wake() } }) }") == 1
                )
            }

            @Test func `a kept, awaited or returned task is not`() {
                #expect(Self.findings("func f() { saveTask = Task { await save() } }") == 0)
                #expect(Self.findings("func f() async { let t = Task { await save() }; await t.value }") == 0)
                #expect(Self.findings("func f() async { await withTaskGroup(of: Void.self) { group in group.addTask { } } }") == 0)
                #expect(Self.findings("func f() -> Task<Void, Never> { Task { await save() } }") == 0)
                #expect(Self.findings("let tasks = items.map { item in Task { await save(item) } }") == 0)
                #expect(Self.findings("var task: Task<Void, Never> { Task { await save() } }") == 0)
            }

            @Test func `tests and executable targets are not checked`() {
                #expect(Self.findings("func f() { Task { await save() } }", file: "Tests/Consumer Tests/File.swift") == 0)
                #expect(Self.findings("Task { await save() }", file: "Sources/Tool/main.swift") == 0)
                #expect(Self.findings("@main struct Tool { static func main() { Task { await save() } } }", file: "Sources/Tool/Tool.swift") == 0)
                #expect(
                    Self.findings(
                        "func f() { Task { await save() } }",
                        file: "Sources/Tool/Save.swift",
                        files: ["Sources/Tool/main.swift": "run()"]
                    ) == 0
                )
            }

            @Test func `the rule's controls hold`() {
                for outcome in Lint.Rule.`discarded task`.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }
#endif
