#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unchecked call site`: Self {
            Self(
                "unchecked call site",
                statement: "`__unchecked:` at a call site is a Tier-5 last-resort bypass of the typed system.",
                reason: "Prefer `.retag()` (Tier 1) or `.map()` (Tier 2) before resorting to `__unchecked:`. The [CONV-001] "
                    + "extension-init bottom-out does NOT fire: a call sitting directly in an `extension` initializer's "
                    + "body that constructs that extension's own type. Nor does a call that builds its own enclosing "
                    + "type's value anywhere in that type's declaration or extensions: the type validates its parts "
                    + "itself. The code changes: a bottom-out spelled some other way — a private same-package factory "
                    + "function outside the type, or an init constructing a sibling type — moves into the declaration or "
                    + "an extension of the type it constructs, where the construction is that type's own; anywhere else, "
                    + "use `.retag()` or `.map()`.",
                basis: .judgement("CONV-016"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "an `__unchecked:` argument of a construction; method calls, a type's own construction, and a source "
                        + "of a package that owns a vocabulary type are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "consumer bypass",
                        at: "Sources/Unchecked Consumer/ConsumerBypass.swift",
                        "let value = Cardinal(__unchecked: raw)"
                    ),
                    .passes(
                        "declaration parameter",
                        at: "Sources/Unchecked Consumer/DeclarationParameter.swift",
                        "struct Cardinal { init(__unchecked _: Int) {} }"
                    ),
                    .passes(
                        "own constant",
                        at: "Sources/Unchecked Consumer/Constants.swift",
                        "extension Cardinal { static let zero = Self(__unchecked: (), 0); static let one = Cardinal(__unchecked: (), 1) }"
                    ),
                    .breach(
                        "foreign constant",
                        at: "Sources/Unchecked Consumer/ForeignConstant.swift",
                        "extension Ordinal { static let zero = Cardinal(__unchecked: (), 0) }"
                    ),
                    .passes(
                        "own construction",
                        at: "Sources/Unchecked Consumer/Domain.swift",
                        "extension IETF.RFC.Domain { public static let root = IETF.RFC.Domain(__unchecked: (), labels: []); "
                            + "public init(_ text: String) throws { let labels = try Self.labels(text); "
                            + "self = Domain(__unchecked: (), labels: labels) } }\n"
                            + "struct Charset { static func parse(_ text: String) -> Charset { Charset(__unchecked: (), rawValue: text) } }"
                    ),
                    .passes(
                        "method label",
                        at: "Sources/Unchecked Consumer/MethodLabel.swift",
                        "func f() { buffer.take(__unchecked: index) }"
                    ),
                    .passes(
                        "extension initializer bottom out",
                        at: "Sources/Unchecked Consumer/ExtensionInitializer.swift",
                        "extension Cardinal { init(validated value: Int) { "
                            + "self.init(__unchecked: value) } }"
                    ),
                ]
            )
        }
    }
#endif
