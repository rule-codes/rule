#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `do throws for typed catch with throw`: Self {
            Self(
                "do throws for typed catch with throw",
                statement: "bare `do { throw … } catch { … }` erases the concrete error type.",
                reason: "Use `do throws(E) { throw … } catch { … }`.",
                basis: .judgement("IMPL-075"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `do` with a `catch` and no `throws` clause whose body throws and has no unmarked `try`; nested `do` "
                        + "blocks and closures are not looked into",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "bare do throw",
                        at: "Sources/Throws Consumer/BareDoThrow.swift",
                        "do { throw Read.Error.invalid } catch { handle(error) }"
                    ),
                    .passes(
                        "typed do",
                        at: "Sources/Throws Consumer/TypedDoThrow.swift",
                        "do throws(Read.Error) { throw .invalid } catch { handle(error) }"
                    ),
                    .passes(
                        "propagating try",
                        at: "Sources/Throws Consumer/DoTryAndThrow.swift",
                        "do { try load(); throw Read.Error.invalid } catch { handle(error) }"
                    ),
                ]
            )
        }
    }
#endif
