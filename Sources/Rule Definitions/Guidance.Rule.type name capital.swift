#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `type name capital`: Self {
            Self(
                "type name capital",
                statement: "a type name must start with an uppercase letter (after any leading underscores).",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "lowercase",
                        "the type name `‹name›` must start with an uppercase letter (after any leading underscores); rename it in "
                            + "UpperCamelCase."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "the names of structs, enums, classes, actors and protocols in files under `Sources/`; typealiases and other "
                        + "files are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "lowercase struct",
                        at: "Sources/Naming Core/iTunes.swift",
                        "public struct iTunes {}"
                    ),
                    .passes(
                        "uppercase types",
                        at: "Sources/Naming Core/Value.swift",
                        "struct Value {}\nenum Kind {}\nclass Box {}\nactor Worker {}\nprotocol Carrier {}"
                    ),
                    .passes(
                        "underscored uppercase",
                        at: "Sources/Naming Core/Storage.swift",
                        "public protocol __HashTableProtocol {}\npublic struct _Storage {}"
                    ),
                    .breach(
                        "underscored lowercase",
                        at: "Sources/Naming Core/Storage.swift",
                        "struct _storage {}"
                    ),
                    .passes(
                        "backticked names",
                        at: "Sources/Naming Core/Sections.swift",
                        "extension ISO_32000 { public enum `10` {} }\npublic protocol `Protocol` {}\nstruct `Binary data` {}"
                    ),
                    .breach(
                        "backticked lowercase",
                        at: "Sources/Naming Core/Default.swift",
                        "enum `default` {}"
                    ),
                    .passes(
                        "typealias out of scope",
                        at: "Sources/Naming Core/Tags.swift",
                        "public typealias circle = SVG.Circle"
                    ),
                    .passes(
                        "tests out of scope",
                        at: "Tests/Naming Core Tests/Value Tests.swift",
                        "@Suite struct unit {}"
                    ),
                ]
            )
        }
    }
#endif
