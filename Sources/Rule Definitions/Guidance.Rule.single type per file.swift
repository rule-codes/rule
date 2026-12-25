#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `single type per file`: Self {
            Self(
                "single type per file",
                statement: "each `.swift` source file MUST contain exactly one type declaration (`struct`, `class`, `enum`, "
                    + "`actor`, `protocol`).",
                reason: "Multiple `extension` declarations of the enclosing type are permitted. Move additional types to "
                    + "their own files; the file naming convention [API-IMPL-006] requires the file name to match the "
                    + "type's nested path.",
                basis: .judgement("API-IMPL-005"),
                fix: nil,
                applies: .not(.path(containing: "/Generated/")),
                check: .detector(
                    sees: "the second and later file-level types that are not private in a file; `Tests`, `Experiments` and `Examples` are "
                        + "passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "private helper",
                        at: "Sources/Structure Core/Value.swift",
                        "struct Value: Codable { let a: Int }\nextension Value { private enum CodingKeys: String, CodingKey { case a } "
                            + "}\nfileprivate struct Helper {}"
                    ),
                    .breach(
                        "two declarations",
                        at: "Sources/Structure Core/First.swift",
                        "struct First {}\nstruct Second {}"
                    ),
                    .passes(
                        "one declaration",
                        at: "Sources/Structure Core/First.swift",
                        "struct First {}"
                    ),
                    .passes(
                        "test scope",
                        at: "Tests/Structure Tests/First Tests.swift",
                        "struct First {}\nstruct Second {}"
                    ),
                    .outside(
                        "in a generated file",
                        at: "Sources/Vendor/Generated/Vendor.Types.1.swift",
                        "struct First {}\nstruct Second {}"
                    ),
                ]
            )
        }
    }
#endif
