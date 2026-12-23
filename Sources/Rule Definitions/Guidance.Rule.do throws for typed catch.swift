#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `do throws for typed catch`: Self {
            Self(
                "do throws for typed catch",
                statement: "bare `do { try ... } catch { }` erases the concrete error type.",
                reason: "Use `do throws(E) { try ... } catch { }` to preserve `E` in the catch binding. If the callee throws "
                    + "UNTYPED (cross-module APIs such as a server's run loop or `try await task.value`) there is no `E` "
                    + "to name: rethrow it as the caller's typed error instead — a bare `do` with one `catch { throw ... "
                    + "}` inside a function declared `throws(E)` is not reported, unless the file itself declares a callee "
                    + "of the `do` with a typed `throws(...)`. Where an untyped failure is handled on the spot, say so with "
                    + "`do throws(any Swift.Error)`, which is reported only over a callee the file declares typed. A catch "
                    + "that discards the failure without reading `error` is not reported either.",
                basis: .judgement("IMPL-075"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `do` with no `throws` clause and an unmarked `try`, whose catches have no pattern and read `error`; a "
                        + "rethrow as a typed error that calls nothing typed in the file is passed over; a `do throws(any Error)` "
                        + "over a callee typed in the file",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "bare do try",
                        at: "Sources/Throws Consumer/BareDoTry.swift",
                        "do { try load() } catch { handle(error) }"
                    ),
                    .passes(
                        "typed do",
                        at: "Sources/Throws Consumer/TypedDoTry.swift",
                        "do throws(Read.Error) { try load() } catch { handle(error) }"
                    ),
                    .breach(
                        "any Error over a callee typed in the file",
                        at: "Sources/Throws Consumer/ErasedDoTry.swift",
                        "func load() throws(Read.Error) {}\n"
                            + "func run() { do throws(any Swift.Error) { try load() } catch { handle(error) } }"
                    ),
                    .passes(
                        "optional try",
                        at: "Sources/Throws Consumer/OptionalDoTry.swift",
                        "do { _ = try? load() } catch { handle(error) }"
                    ),
                    .passes(
                        "error unused",
                        at: "Sources/Throws Consumer/UnusedErrorDoTry.swift",
                        "do { try load() } catch { fallback() }"
                    ),
                    .passes(
                        "cast pattern",
                        at: "Sources/Throws Consumer/CastPatternDoTry.swift",
                        "do { try load() } catch let failure as Read.Error { handle(failure) } catch { log(error) }"
                    ),
                    .passes(
                        "rethrown as the caller's typed error",
                        at: "Sources/Throws Consumer/RethrowDoTry.swift",
                        "func run() throws(Server.Error) { do { try app.run() } catch { throw .run(error) } }"
                    ),
                    .breach(
                        "rethrown from a callee typed in the file",
                        at: "Sources/Throws Consumer/RethrowTypedDoTry.swift",
                        "func load() throws(Read.Error) {}\n"
                            + "func run() throws(Server.Error) { do { try load() } catch { throw .read(error) } }"
                    ),
                ]
            )
        }
    }
#endif
