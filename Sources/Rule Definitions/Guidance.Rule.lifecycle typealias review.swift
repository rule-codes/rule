#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `lifecycle typealias review`: Self {
            Self(
                "lifecycle typealias review",
                statement: "typealias `Error = <Domain>.Lifecycle.Error` adopts a SHARED lifecycle-error type.",
                reason: "Confirm the primitive actually produces EVERY case of the lifecycle type.",
                basis: .judgement("API-ERR-008"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `typealias Error` whose right side is a `Lifecycle.Error`; an alias of another name is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "shared lifecycle error",
                        at: "Sources/Throws Consumer/SharedLifecycleError.swift",
                        "typealias Error = Async.Lifecycle.Error"
                    ),
                    .passes(
                        "domain error",
                        at: "Sources/Throws Consumer/DomainError.swift",
                        "typealias Error = Async.Parse.Error"
                    ),
                    .passes(
                        "nonerror alias",
                        at: "Sources/Throws Consumer/FailureAlias.swift",
                        "typealias Failure = Async.Lifecycle.Error"
                    ),
                ]
            )
        }
    }
#endif
