#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `frozen caseless enum`: Self {
            Self(
                "frozen caseless enum",
                statement: "An enum without cases MUST NOT be `@frozen`.",
                reason: "`@frozen` promises that no case is added, and a namespace or a tag without cases has none to promise about.",
                basis: .judgement(nil),
                fix: "remove `@frozen`",
                applies: .always,
                check: .detector(
                    sees: "an enum with the attribute `@frozen` and no `case` among its members, those under `#if` included",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "frozen namespace",
                        at: "Sources/Structure Core/Value.swift",
                        "@frozen\npublic enum Value {}"
                    ),
                    .breach(
                        "frozen namespace with members",
                        at: "Sources/Structure Core/Value.swift",
                        "@frozen public enum Value { public struct Metadata {} }"
                    ),
                    .passes(
                        "namespace",
                        at: "Sources/Structure Core/Value.swift",
                        "public enum Value {}"
                    ),
                    .passes(
                        "frozen enum with a case",
                        at: "Sources/Structure Core/Value.swift",
                        "@frozen\npublic enum Value { case ready }"
                    ),
                    .passes(
                        "frozen enum with a case under a condition",
                        at: "Sources/Structure Core/Value.swift",
                        "@frozen\npublic enum Value {\n#if os(Linux)\ncase ready\n#endif\n}"
                    ),
                ]
            )
        }
    }
#endif
