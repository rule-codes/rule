#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `platform floor`: Self {
            Self(
                "platform floor",
                statement: "the package must declare `platforms:` with the five Apple platforms at `.v27`.",
                reason: nil,
                basis: .judgement("PACKAGE-PLATFORM-FLOOR"),
                fix: nil,
                cases: [
                    .init("platforms missing", "the package must declare `platforms:` with the five Apple platforms at `.v27`."),
                    .init("platform missing", "`.‹platform›(.v27)` is missing from `platforms:`."),
                    .init("platform version", "`.‹platform›` must use `.v27`, not `.‹version›`."),
                ],
                applies: .manifest,
                check: .detector(
                    sees: "the `platforms:` argument of the `Package` call of a manifest; a manifest without that call is passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "five at 27",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", platforms: [.macOS(.v27), .iOS(.v27), "
                            + ".tvOS(.v27), .watchOS(.v27), .visionOS(.v27)])"
                    ),
                    .breach(
                        "missing visionOS",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", platforms: [.macOS(.v27), .iOS(.v27), "
                            + ".tvOS(.v27), .watchOS(.v27)])"
                    ),
                    .breach(
                        "lower version",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", platforms: [.macOS(.v26), .iOS(.v27), "
                            + ".tvOS(.v27), .watchOS(.v27), .visionOS(.v27)])"
                    ),
                    .breach(
                        "undeclared",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\")"
                    ),
                ]
            )
        }
    }
#endif
