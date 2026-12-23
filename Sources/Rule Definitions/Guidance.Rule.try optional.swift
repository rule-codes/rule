#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `try optional`: Self {
            Self(
                "try optional",
                statement: "`try?` swallows the thrown error and returns `nil`, erasing both the error type and the error instance.",
                reason: "Prefer typed throws (`throws(E)`) so the error path stays explicit and recoverable. Past incident: `try? "
                    + "input.advance()` swallowed `EAGAIN` causing the Linux hot-spin in the IO Notification.wait() site. If you "
                    + "genuinely want to discard the error, use `do { ... } catch { }` with a catch that does not read `error` "
                    + "(or `do throws(E) { ... } catch { }` when the callee's error is TYPED), so the discard is local and "
                    + "visible. If the callee throws UNTYPED (cross-module APIs such as a server's run loop or `try await "
                    + "task.value`) and the failure matters, rethrow it as the caller's typed error: a bare `do { try ... } "
                    + "catch { throw .wrapped(error) }` inside a function declared `throws(E)` passes [IMPL-075].",
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "every `try?`; one inside a `defer` of the same function body is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "erased failure",
                        at: "Sources/Try Consumer/OptionalTry.swift",
                        "let value = try? load()"
                    ),
                    .passes(
                        "deferred cleanup",
                        at: "Sources/Try Consumer/Cleanup.swift",
                        "func f() throws { defer { try? handle.close() }; try work() }"
                    ),
                    .breach(
                        "in an expectation",
                        at: "Tests/Try Consumer Tests/Load Tests.swift",
                        "@Test func `loads`() { #expect((try? load()) == nil) }"
                    ),
                    .passes(
                        "propagating try",
                        at: "Sources/Try Consumer/PropagatingTry.swift",
                        "let value = try load()"
                    ),
                    .passes(
                        "forced try",
                        at: "Sources/Try Consumer/ForcedTry.swift",
                        "let value = try! load()"
                    ),
                ]
            )
        }
    }
#endif
