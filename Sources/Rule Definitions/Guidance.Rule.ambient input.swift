#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `ambient input`: Self {
            Self(
                "ambient input",
                statement: "time, identifiers and randomness are inputs to everything in a root.",
                reason: nil,
                basis: .judgement("E1"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a date, UUID, clock or random draw that code in a root makes for itself, and in tests also a read "
                        + "of the environment; a leaf, a known value, a draw from a generator handed in and a live test target "
                        + "are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "date and uuid",
                        at: "Sources/Census Store/Store+session.swift",
                        count: 2,
                        "func session() -> Session { Session(id: UUID(), opened: Date()) }"
                    ),
                    .breach(
                        "random without generator",
                        at: "Sources/Census/Token.swift",
                        count: 2,
                        "let token = UInt64.random(in: 0...UInt64.max)\nlet now = Date.now"
                    ),
                    .breach(
                        "other draws",
                        at: "Sources/Census/Draw.swift",
                        count: 5,
                        "let coin = Bool.random()\nlet pick = options.randomElement()\nlet order = options.shuffled()\n"
                            + "let id = UUID.init()\nlet later = Date(timeIntervalSinceNow: 60)"
                    ),
                    .breach(
                        "clock read",
                        at: "Sources/Census Store/Store+timing.swift",
                        count: 2,
                        "let start = ContinuousClock.now\nlet wake = SuspendingClock.Instant.now"
                    ),
                    .passes(
                        "taken as parameters",
                        at: "Sources/Census Store/Store+session.swift",
                        "func session(id: UUID, at date: Date, using generator: inout some RandomNumberGenerator) "
                            + "-> Session {\n    Session(id: id, opened: date, salt: .random(in: 0...9, using: &generator))\n}"
                    ),
                    .outside(
                        "in a leaf",
                        at: "census-server/Sources/Census Server/Server.swift",
                        "let now = Date()"
                    ),
                ]
            )
        }
    }
#endif
