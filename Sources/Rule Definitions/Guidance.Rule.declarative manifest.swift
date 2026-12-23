#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `declarative manifest`: Self {
            let tail = """
                for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
                    target.swiftSettings = (target.swiftSettings ?? []) + [
                        .strictMemorySafety(),
                        .enableUpcomingFeature("ExistentialAny"),
                        .enableUpcomingFeature("InternalImportsByDefault"),
                        .enableUpcomingFeature("MemberImportVisibility"),
                        .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
                        .enableUpcomingFeature("InferIsolatedConformances"),
                        .enableExperimentalFeature("Lifetimes"),
                        .treatAllWarnings(as: .error),
                    ]
                }

                """
            let repair =
                "Write the package out: literal Package(...) arguments, `let` constants, package.<property>.append(...) or += at "
                + "top level, and #if; one .library per product instead of a map over names."
            let reason = "The canonical settings tail is the one sanctioned loop."
            return Self(
                "declarative manifest",
                statement: "a package manifest is declarative: literal Package(...) arguments, `let` constants, appends at top level, and "
                    + "#if.",
                reason: reason,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "program",
                        "‹construct› makes Package.swift a program, which neither SwiftPM's declarative manifest parser nor rule.codes' "
                            + "manifest rules can read. \(repair) \(reason)"
                    ),
                    .init(
                        "target dependency extension",
                        "an `extension Target.Dependency` whose members stand in for dependencies (write each one out as "
                            + "`.product(name: \"…\", package: \"…\")` or `.target(name: \"…\")`) makes Package.swift a program, which "
                            + "neither SwiftPM's declarative manifest parser nor rule.codes' manifest rules can read. \(repair) \(reason)"
                    ),
                    .init(
                        "string extension",
                        "an `extension String` whose constants stand in for names (write each name as a string literal) makes "
                            + "Package.swift a program, which neither SwiftPM's declarative manifest parser nor rule.codes' manifest rules "
                            + "can read. \(repair) \(reason)"
                    ),
                ],
                applies: .manifest,
                check: .detector(
                    sees: "the top-level statements of a manifest and the closures in them; imports, `let` constants, `#if`, appends to "
                        + "a property of `package` and the loop over `package.targets` are passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "literal",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", products: [.library(name: \"A\", targets: [\"A\"])])\n\n"
                            + tail
                    ),
                    .breach(
                        "mapped products",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\")\n"
                            + "package.products += [\"A\"].map { .library(name: $0, targets: [$0]) }\n"
                    ),
                    .breach(
                        "dependency accessor",
                        at: "Package.swift",
                        "extension Target.Dependency {\n    static var owner: Self { .product(name: \"Owner\", package: \"swift-owner\") }\n"
                            + "}\n\n"
                            + "let package = Package(name: \"Fixture\", targets: [.target(name: \"A\", dependencies: [.owner])])\n"
                    ),
                    .breach(
                        "name constant",
                        at: "Package.swift",
                        "extension String {\n    static let owner: Self = \"Owner\"\n}\n\n"
                            + "let package = Package(name: \"Fixture\", targets: [.target(name: .owner)])\n"
                    ),
                    .passes(
                        "literal names",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", targets: [.target(name: \"A\", dependencies: "
                            + "[.product(name: \"Owner\", package: \"swift-owner\"), .target(name: \"B\")]), .target(name: \"B\")])\n"
                    ),
                    .breach(
                        "loop",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\")\nfor target in extra {\n    target.swiftSettings = []\n}\n"
                    ),
                ]
            )
        }
    }
#endif
