#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `standard name`: Self {
            let part = Lint.Place.Repository("iso-9613-1", kind: "standard", namespaces: ["iso", "iso-9613"])
            let orphan = Lint.Place.Repository("iso-9613-1", kind: "standard", namespaces: ["iso"])
            let edition = Lint.Place.Repository("nist-fips-186-5", kind: "standard", namespaces: ["nist", "nist-fips"])
            let statement =
                "a standards package is named for its standard's body and number without the edition, `{body}-{identifier}` in "
                + "lowercase words, and its primary target is the same words in the standard's spelling."
            return Self(
                "standard name",
                statement: statement,
                reason: "A part stands in force beside the other parts, so it has a place of its own; an edition is replaced by "
                    + "the next one, and a name that carries it changes for every user at each edition.",
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "no standard target",
                        "\(statement) `‹name›` has no target `‹spelled›` in the standard's spelling; name the package and its primary "
                            + "target for the document. A hyphen the standard writes in its own name stays in the target, as in `ISO "
                            + "9613-1`."
                    ),
                    .init(
                        "number without a family",
                        "`‹name›` has the number `‹number›` after another number, and the fleet has no repository `‹family›`. If the "
                            + "next number would put this text out of force, it is an edition: leave it out of the name and state it in "
                            + "the README. If both can be in force, it is a part: make `‹family›` the namespace repository above it."
                    ),
                ],
                applies: .manifest,
                check: .detector(
                    sees: "the package name of a root manifest, whether it is in lowercase words, whether a regular target has the "
                        + "same words, and whether a number after another number has a repository of the fleet above it",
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
                        at: Lint.Place("Package.swift", in: part),
                        "let package = Package(name: \"iso-9613-1\", targets: [.target(name: \"ISO 9613-1\")])"
                    ),
                    .breach(
                        "part without its family",
                        at: Lint.Place("Package.swift", in: orphan),
                        "let package = Package(name: \"iso-9613-1\", targets: [.target(name: \"ISO 9613-1\")])"
                    ),
                    .breach(
                        "edition in the name",
                        at: Lint.Place("Package.swift", in: edition),
                        "let package = Package(name: \"nist-fips-186-5\", targets: [.target(name: \"NIST FIPS 186-5\")])"
                    ),
                    .passes(
                        "a body's namespace",
                        at: "Package.swift",
                        "let package = Package(name: \"iso-publications\", targets: [.target(name: \"ISO\")])"
                    ),
                    .breach(
                        "document number without its body",
                        at: "Package.swift",
                        "let package = Package(name: \"nist-fips-186\", targets: [.target(name: \"FIPS 186\")])"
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
