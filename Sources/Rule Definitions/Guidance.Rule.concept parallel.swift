#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `concept parallel`: Self {
            Self(
                "concept parallel",
                statement: "a concept belongs to the target that owns it.",
                reason: nil,
                basis: .judgement(nil),
                fix: "use the owner instead of a second implementation.",
                cases: [
                    .init("parallel", "`‹name›` belongs to the target `‹owner›`. Fix: use the owner instead of a second implementation.")
                ],
                applies: .always,
                check: .detector(
                    sees: "references to the keychain functions and top-level types named for a concept, outside the target "
                        + "that owns it; tests and files outside a target are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "framework call",
                        at: "Sources/Ledger Security/Read.swift",
                        "let status = SecItemCopyMatching(query, &item)"
                    ),
                    .breach(
                        "top-level type",
                        at: "Sources/Paths/Path.swift",
                        "public struct Path: Sendable {}"
                    ),
                    .passes(
                        "framework call in its owner",
                        at: "Sources/Keychain Security/Keychain.Item.swift",
                        "let status = SecItemCopyMatching(query, &item)"
                    ),
                    .passes(
                        "type in its owner",
                        at: "Sources/Path/Path.swift",
                        "public struct Path: Sendable {}"
                    ),
                    .passes(
                        "keychain in its owner",
                        at: "Sources/Keychain/Keychain.swift",
                        "public enum Keychain {}"
                    ),
                    .breach(
                        "keychain outside its owner",
                        at: "Sources/Keychain Security/Keychain.swift",
                        "public enum Keychain {}"
                    ),
                    .passes(
                        "nested type",
                        at: "Sources/Geometry/Geometry.Path.swift",
                        "extension Geometry {\n    public struct Path {}\n}\nextension License {\n    public struct Keychain {}\n}"
                    ),
                    .passes(
                        "test",
                        at: "Tests/Ledger Tests/Read.swift",
                        "let status = SecItemCopyMatching(query, &item)"
                    ),
                    .passes(
                        "in a comment or string",
                        at: "Sources/Ledger/Notes.swift",
                        "// SecItemAdd is not used here\nlet name = \"SecItemAdd\""
                    ),
                ]
            )
        }
    }
#endif
