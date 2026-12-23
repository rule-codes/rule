#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `string catalog`: Self {
            Self(
                "string catalog",
                statement: "a product's words live in its `Words` target; a String Catalog holds only what the system reads from "
                    + "one: `Info.plist` strings, App Shortcuts phrases and App Intents titles.",
                reason: nil,
                basis: .judgement("V2"),
                fix: nil,
                applies: .manifestFile,
                check: .detector(
                    sees: "from a manifest, the String Catalogs under `Sources`; `InfoPlist.xcstrings`, "
                        + "`AppShortcuts.xcstrings` and keys that stand as literals in a file that imports AppIntents are "
                        + "passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "of the interface",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(documents: [
                                "Sources/Census App/Localizable.xcstrings",
                                "Sources/Census App/InfoPlist.xcstrings",
                            ])
                        ),
                        "let package = Package(name: \"census-app\")"
                    ),
                    .passes(
                        "what the system reads",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(documents: [
                                "Sources/Census App/InfoPlist.xcstrings",
                                "Sources/Census App/AppShortcuts.xcstrings",
                            ])
                        ),
                        "let package = Package(name: \"census-app\")"
                    ),
                ]
            )
        }
    }
#endif
