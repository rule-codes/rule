#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `nested tag`: Self {
            Self(
                "nested tag",
                statement: "empty `Tag` sub-type nested inside another type — the surrounding namespace MUST play the phantom "
                    + "role directly.",
                reason: "Use `Property<Order, T>` / `Tagged<Order, T>` instead of `Property<Order.Tag, T>` / "
                    + "`Tagged<Order.Tag, T>`.",
                basis: .judgement("API-NAME-010a"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "an empty struct or enum `Tag` inside a type or extension; one with stored data or cases, or one that conforms "
                        + "to more than marker protocols in the same file, is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "empty nested",
                        at: "Sources/Naming Core/EmptyNestedTag.swift",
                        "enum Order { enum Tag {} }"
                    ),
                    .passes(
                        "top level",
                        at: "Sources/Naming Core/TopLevelTag.swift",
                        "enum Tag {}"
                    ),
                    .passes(
                        "witness key in same file",
                        at: "Sources/Naming Core/WitnessTag.swift",
                        "extension Test.Trait { public struct Tag: Sendable {} }\nextension Test.Trait.Tag: Witness.Key { "
                            + "public static var liveValue: Int { 0 } }"
                    ),
                    .breach(
                        "with members only",
                        at: "Sources/Naming Core/MemberTag.swift",
                        "enum Order { enum Tag { static let name = \"order\" } }"
                    ),
                    .breach(
                        "marker conformances only",
                        at: "Sources/Naming Core/MarkerTag.swift",
                        "enum Order { enum Tag: Sendable, Hashable {} }\nextension Order.Tag: Equatable {}"
                    ),
                    .breach(
                        "behaviour on another type",
                        at: "Sources/Naming Core/OtherBehaviour.swift",
                        "enum Order { enum Tag {} }\nextension Order: Witness.Key { static var liveValue: Int { 0 } }"
                    ),
                    .passes(
                        "data bearing",
                        at: "Sources/Naming Core/DataBearingTag.swift",
                        "enum Order { struct Tag { let value: Int } }"
                    ),
                ]
            )
        }
    }
#endif
