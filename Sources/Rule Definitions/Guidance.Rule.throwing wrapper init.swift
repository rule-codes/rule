#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `throwing wrapper init`: Self {
            Self(
                "throwing wrapper init",
                statement: "throwing init body is a single `try base.init(...)` forward with no additional validation.",
                reason: "If the wrapper specializes to a stricter invariant than its base, the wrapper's invariant is "
                    + "silently violable. Add the wrapper's validation after the base-init call, or rewrite the init to "
                    + "validate the wrapper invariant directly. An init that delegates to another init of its own type "
                    + "(`try self.init(…)`, `try Self(…)`) does not fire: that init's validation runs.",
                basis: .judgement("PATTERN-020"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a throwing initializer whose one statement forwards with `try` to another type's initializer; extensions of "
                        + "standard-library value types are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "base forward",
                        at: "Sources/Structure Core/Wrapper.swift",
                        "struct Wrapper { init(_ raw: Int) throws { self.base = try Base(raw) } }"
                    ),
                    .passes(
                        "validates invariant",
                        at: "Sources/Structure Core/Wrapper.swift",
                        "struct Wrapper { init(_ raw: Int) throws { "
                            + "self.base = try Base(raw); try validate(base) } }"
                    ),
                    .passes(
                        "delegating to its own type",
                        at: "Sources/Structure Core/Domain.swift",
                        "struct Domain { init(_ text: String) throws { try self.init(labels: text.split()) } "
                            + "init(bytes: [UInt8]) throws { self = try Self(String(bytes)) } }"
                    ),
                    .passes(
                        "lax primitive",
                        at: "Sources/Structure Core/Int.swift",
                        "extension Int { init(_ value: Wrapper) throws { "
                            + "self = try UInt(value) } }"
                    ),
                ]
            )
        }
    }
#endif
