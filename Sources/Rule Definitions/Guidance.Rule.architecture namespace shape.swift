#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `architecture namespace shape`: Self {
            Self(
                "architecture namespace shape",
                statement: "a caseless enum is a namespace — it is uninhabited, so this instance member can never be called.",
                reason: "Either mark the member `static` (namespace intent) or make the type inhabited: add cases, or "
                    + "declare a `struct` (value intent).",
                basis: .judgement("ARCH-FOUND-001"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "the instance members and initializers of an enum with no cases and no inheritance clause; static "
                        + "members are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "instance member",
                        at: "Sources/Architecture Core/InstanceMember.swift",
                        "public enum Render { public func run() {} }"
                    ),
                    .passes(
                        "static member",
                        at: "Sources/Architecture Core/StaticMember.swift",
                        "public enum Render { public static func run() {} }"
                    ),
                    .passes(
                        "inhabited enum",
                        at: "Sources/Architecture Core/InhabitedEnum.swift",
                        "public enum Render { case ready; public func run() {} }"
                    ),
                ]
            )
        }
    }
#endif
