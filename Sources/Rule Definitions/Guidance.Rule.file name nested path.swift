#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `file name nested path`: Self {
            Self(
                "file name nested path",
                statement: "a file's name matches the declared type's nested path.",
                reason: nil,
                basis: .judgement("API-IMPL-006"),
                fix: nil,
                cases: [
                    .init(
                        "mismatch",
                        "file name '‹file›.swift' does not match the declared type's nested path '‹path›'; rename to '‹path›.swift'"
                    )
                ],
                applies: .not(.path(containing: "/Generated/")),
                check: .detector(
                    sees: "the name of a file under `Sources/` that declares one type, against that type's nested path; an upstream package, "
                        + "entry points and names with `+` or ` where ` are passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "backticked name",
                        at: "Sources/Structure Core/Lint.Rule.Path Grammar.swift",
                        "extension Lint.Rule { struct `Path Grammar` {} }"
                    ),
                    .passes(
                        "hoisted type",
                        at: "Sources/Structure Core/Parser.Error.swift",
                        "struct __ParserError {}"
                    ),
                    .passes(
                        "upstream licensed package",
                        at: Lint.Place(
                            "Sources/Structure Core/Array.swift",
                            beside: Lint.Place.Surroundings(
                                license: .text("MIT License\n\nCopyright (c) 2025 Point-Free, Inc.\n\nPermission is hereby granted")
                            )
                        ),
                        "enum Array { struct Dynamic {} }"
                    ),
                    .passes(
                        "own module selector",
                        at: "Sources/Cyclic/Cyclic.Group.Modulus.swift",
                        "extension Cyclic::Cyclic.Group { public struct Modulus { public let value: Int } }"
                    ),
                    .passes(
                        "stdlib module selector",
                        at: "Sources/Coder/Swift.String.Coder.swift",
                        "extension Swift::String { public struct Coder { public let value: Int } }"
                    ),
                    .breach(
                        "mismatched basename",
                        at: "Sources/Structure Core/Array.swift",
                        "enum Array { struct Dynamic {} }"
                    ),
                    .passes(
                        "matching basename",
                        at: "Sources/Structure Core/Array.Dynamic.swift",
                        "enum Array { struct Dynamic {} }"
                    ),
                    .passes(
                        "fuller path",
                        at: "Sources/Calendar Gregorian/Gregorian.DateTime.Error.swift",
                        "extension DateTime { public struct Error {} }"
                    ),
                    .passes(
                        "test scope",
                        at: "Tests/Structure Tests/Array.swift",
                        "enum Array { struct Dynamic {} }"
                    ),
                    .outside(
                        "in a generated file",
                        at: "Sources/Vendor/Generated/Vendor.Types.1.swift",
                        "extension Vendor { struct Order {} }"
                    ),
                ]
            )
        }
    }
#endif
