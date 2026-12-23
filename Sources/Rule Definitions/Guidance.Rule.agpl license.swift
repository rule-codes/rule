#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `agpl license`: Self {
            .`agpl license`(published: true)
        }

        public static var `agpl license in private repository`: Self {
            .`agpl license`(published: false)
        }

        public static func `agpl license`(published: Bool) -> Self {
            let source = "let package = Package(name: \"Fixture\")"
            func root(_ license: Lint.Place.License) -> Lint.Place {
                Lint.Place("Package.swift", beside: Lint.Place.Surroundings(license: license))
            }
            let examples: [Example]
            if published {
                let title: String = "GNU AFFERO GENERAL PUBLIC LICENSE\nVersion 3, 19 November 2007\n\n" + agpl
                let reflowed: String = "# GNU Affero General Public License\n\n**" + agpl.split(separator: "\n").joined(separator: " ") + "**"
                examples = [
                    .passes("agpl text", at: root(.text(title)), source),
                    .passes("reflowed markdown text", at: root(.text(reflowed)), source),
                    .breach("truncated agpl terms", at: root(.text(String(agpl.dropLast(200)))), source),
                    .breach("missing file", at: root(.absent), source),
                    .breach(
                        "other license",
                        at: root(.text("MIT License\n\nPermission is hereby granted, free of charge, to any person obtaining a copy")),
                        source
                    ),
                    .breach(
                        "apache with own holder",
                        at: root(.text("Apache License\nVersion 2.0, January 2004\n\nCopyright 2025 Coen ten Thije Boonkkamp")),
                        source
                    ),
                    .passes(
                        "upstream holder",
                        at: root(.text("MIT License\n\nCopyright (c) 2025 Point-Free, Inc.\n\nPermission is hereby granted")),
                        source
                    ),
                    .passes(
                        "upstream holder without (c)",
                        at: root(.text("Apache License\nVersion 2.0, January 2004\n\nCopyright 2022 The SwiftASN1 Project")),
                        source
                    ),
                    .breach(
                        "own holder",
                        at: root(.text("MIT License\n\nCopyright (c) 2026 Swift Institute\n\nPermission is hereby granted")),
                        source
                    ),
                    .breach(
                        "license author",
                        at: root(.text("GNU Affero General Public License\n\n_Copyright © 2007 Free Software Foundation, Inc._")),
                        source
                    ),
                    .outside("unread", at: "Package.swift", source),
                    .outside(
                        "nested manifest",
                        at: Lint.Place("Runner/Package.swift", beside: Lint.Place.Surroundings(license: .absent)),
                        "let package = Package(name: \"Runner\")"
                    ),
                ]
            } else {
                examples = [.outside("private repository", at: root(.absent), source)]
            }
            return Self(
                "agpl license",
                statement: "Every package is licensed under the GNU Affero General Public License 3.0.",
                reason: "A package that keeps an upstream holder's licence names that holder in a `Copyright (c) <year> <holder>` line.",
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "no file",
                        "every package is licensed under the GNU Affero General Public License 3.0; the package has no LICENSE.md or "
                            + "LICENSE file at its root. Use the full text of the licence (sections 0 to 17); a package that keeps an "
                            + "upstream holder's licence names that holder in a `Copyright (c) <year> <holder>` line."
                    ),
                    .init(
                        "incomplete terms",
                        "every package is licensed under the GNU Affero General Public License 3.0; the root LICENSE does not carry the "
                            + "complete GNU Affero General Public License 3.0 terms. Use the full text of the licence (sections 0 to 17); "
                            + "a package that keeps an upstream holder's licence names that holder in a `Copyright (c) <year> <holder>` line."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "the licence file at the root of a published package; a private repository, a nested manifest and a package "
                        + "whose licence was not read are passed over",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
