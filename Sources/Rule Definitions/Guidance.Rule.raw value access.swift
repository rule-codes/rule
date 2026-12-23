#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `raw value access`: Self {
            Self(
                "raw value access",
                statement: "`.rawValue` at a consumer call site bypasses the typed-conversion ladder.",
                reason: "These accessors are reserved for the brand-newtype's own initializers — the typed-conversion "
                    + "boundary the ladder terminates in — and same-package implementations. Only the directly enclosing "
                    + "initializer counts; a closure or nested function inside an initializer is ordinary consumer code "
                    + "and still fires. Prefer the typed operation. Same-package implementation sites do NOT fire when the "
                    + "receiver is the enclosing type's own instance — `self.rawValue`, or a parameter written `Self` / "
                    + "the enclosing type's own name (the brand's own operators and serializers). A stored member of "
                    + "`self` (`self.tag.rawValue`) is a foreign brand and still fires. In a same-package implementation "
                    + "the rule reports only a receiver that is provably another type: a local binding is judged by its "
                    + "written type or, without one, by what it is bound from, and a parameter written as a typealias of "
                    + "the enclosing type is that type. A C enum constant imported from a C system module (`SOCK_STREAM` "
                    + "from Glibc, written in C's upper-case spelling) does NOT fire: its raw value is the C integer "
                    + "itself, with no typed conversion above it. An enum of the package with a raw type (`enum Role: "
                    + "String`) does NOT fire when the receiver is a parameter of that type, or is named for it "
                    + "(`timing.restart` for `Restart`): its raw value is the enum's spelling in the format it models, not "
                    + "a bypassed brand. The code changes: call the typed operation, or move the conversion into the "
                    + "brand's own initializer.",
                basis: .judgement("PATTERN-017"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `.rawValue` inside a body; initializers, the type's own instance, enum cases and raw-valued enums, C "
                        + "constants, tests and the vocabulary's own packages are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "consumer",
                        at: "Sources/Raw Value Core/Consumer.swift",
                        "func value(_ tag: Tag) -> Int { tag.rawValue }"
                    ),
                    .passes(
                        "consumer in tests",
                        at: "Tests/Raw Value Tests/Consumer.swift",
                        "func value(_ tag: Tag) -> Int { tag.rawValue }"
                    ),
                    .passes(
                        "initializer boundary",
                        at: "Sources/Raw Value Core/Wrapper.swift",
                        "struct Wrapper { init(_ tag: Tag) { _ = tag.rawValue } }"
                    ),
                    .passes(
                        "enclosing self",
                        at: "Sources/Raw Value Core/Tag.swift",
                        "struct Tag { func value() -> Int { self.rawValue } }"
                    ),
                    .passes(
                        "raw-valued enum of the package",
                        at: "Sources/Raw Value Core/Attribute.swift",
                        "public enum Restart: String { case always }\n"
                            + "func attribute(_ timing: Timing) -> String? { timing.restart?.rawValue }\n"
                            + "func role(_ role: Accessibility.Role) -> String { role.rawValue }\n"
                            + "public enum Role: String { case img }"
                    ),
                    .breach(
                        "brand of the package",
                        at: "Sources/Raw Value Core/Attribute.swift",
                        "public struct Restart: RawRepresentable { public var rawValue: Int }\n"
                            + "func attribute(_ timing: Timing) -> Int? { timing.restart?.rawValue }"
                    ),
                    .passes(
                        "local binding in an implementation",
                        at: "Sources/Raw Value Core/Sum.swift",
                        "extension Cardinal {\n"
                            + "    func sum() -> Int { let first = Self.zero; let next: Cardinal = make(); "
                            + "return first.rawValue + next.rawValue }\n"
                            + "}"
                    ),
                    .passes(
                        "typealias parameter",
                        at: "Sources/Raw Value Core/Count.swift",
                        "extension Cardinal {\n    typealias Count = Cardinal\n"
                            + "    func adding(_ other: Count) -> Int { other.rawValue }\n}"
                    ),
                    .breach(
                        "local binding of a foreign brand",
                        at: "Sources/Raw Value Core/Holder.swift",
                        count: 2,
                        "struct Holder {\n    var tag: Tag\n"
                            + "    func value(_ ordinal: Ordinal) -> Int { let tag = self.tag; let raw: Ordinal = ordinal; "
                            + "return tag.rawValue + raw.rawValue }\n}"
                    ),
                    .passes(
                        "C enum constant",
                        at: "Sources/Raw Value Core/Socket.swift",
                        "#if canImport(Glibc)\nimport Glibc\n#endif\nfunc kind() -> Int32 { Int32(SOCK_STREAM.rawValue) }"
                    ),
                ]
            )
        }
    }
#endif
