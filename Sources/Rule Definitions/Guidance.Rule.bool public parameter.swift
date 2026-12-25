#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `bool public parameter`: Self {
            Self(
                "bool public parameter",
                statement: "public function/initializer signature has a `Bool` parameter.",
                reason: "Use an enum (or named-options struct) so additional states can be added without an API break and so "
                    + "call sites read as intent (`mode: .strict`) rather than magic flags (`strict: true`). "
                    + "`package`-scope and non-public declarations are exempt; closure-typed parameters with internal Bool "
                    + "arguments are exempt. Initializer parameters stored directly as the same-named property are exempt: "
                    + "they mirror a record's Bool field, whose type is the API decision.",
                basis: .judgement("API-IMPL-003"),
                fix: nil,
                applies: .not(.path(containing: "/Generated/")),
                check: .detector(
                    sees: "the `Bool` parameters of public functions and initializers; a result builder method in an extension, an "
                        + "unlabeled or `booleanLiteral` literal witness, and an initializer parameter assigned to the property of the "
                        + "same name are passed over; so is a file under a folder named Generated",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "public bool",
                        at: "Sources/Naming Core/PublicBool.swift",
                        "public func open(create: Bool) {}"
                    ),
                    .passes(
                        "internal bool",
                        at: "Sources/Naming Core/InternalBool.swift",
                        "func open(create: Bool) {}"
                    ),
                    .passes(
                        "enum alternative",
                        at: "Sources/Naming Core/EnumAlternative.swift",
                        "public enum Mode { case create }; public func open(mode: Mode) {}"
                    ),
                    .passes(
                        "memberwise record",
                        at: "Sources/Naming Consumer/MemberwiseRecord.swift",
                        "public struct Flags { public let compressed: Bool; "
                            + "public init(compressed: Bool) { self.compressed = compressed } }"
                    ),
                    .passes(
                        "boolean literal witness",
                        at: "Sources/Naming Consumer/BooleanLiteral.swift",
                        "public struct Flag {}; extension Flag: ExpressibleByBooleanLiteral { "
                            + "public init(booleanLiteral value: Bool) {} }"
                    ),
                    .outside(
                        "in a generated file",
                        at: "Sources/Vendor/Generated/Vendor.Contracts.1.swift",
                        "public func create(name: String, strict: Bool) {}"
                    ),
                ]
            )
        }
    }
#endif
