#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `standard name`: Self {
            let statement =
                "a standards package is named for its standard's body and number, `{body}-{identifier}` in lowercase words, "
                + "and its primary target is the same words in the standard's spelling."
            return Self(
                "standard name",
                statement: statement,
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "no standard target",
                        "\(statement) `‹name›` has no target `‹spelled›` in the standard's spelling; name the package and its primary "
                            + "target for the document. A hyphen the standard writes in its own name stays in the target, as in `ISO "
                            + "9613-1`."
                    )
                ],
                applies: .manifest,
                check: .detector(
                    sees: "the package name of a root manifest, whether it is in lowercase words, and whether a regular target has the "
                        + "same words",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "another spelling",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-rfc-3986\", targets: [.target(name: \"RFC 3986\")])"
                    ),
                    .passes(
                        "body and number",
                        at: "Package.swift",
                        "let package = Package(name: \"ietf-rfc-3986\", targets: [.target(name: \"IETF RFC 3986\")])"
                    ),
                    .passes(
                        "hyphen of a document number",
                        at: "Package.swift",
                        "let package = Package(name: \"nist-fips-186-5\", targets: [.target(name: \"NIST FIPS 186-5\")])"
                    ),
                    .breach(
                        "document number without its body",
                        at: "Package.swift",
                        "let package = Package(name: \"nist-fips-186-5\", targets: [.target(name: \"FIPS 186-5\")])"
                    ),
                    .passes(
                        "domain body",
                        at: "Package.swift",
                        "let package = Package(name: \"dwarfstd-org-dwarf\", targets: [.target(name: \"Dwarfstd Dwarf\")])"
                    ),
                ]
            )
        }
    }
#endif
