#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `path name grammar`: Self {
            .`path name grammar`(files: true)
        }

        public static var `path name grammar of directories`: Self {
            .`path name grammar`(files: false)
        }

        public static func `path name grammar`(files: Bool) -> Self {
            func judgedByFileName(_ name: String, at place: Lint.Place, _ source: String) -> Example {
                files ? .breach(name, at: place, source) : .passes(name, at: place, source)
            }
            let command = "struct Command {}"
            let escaped = "extension ISO.`8825` { public enum EncodingRules {} }"
            let element = "@Suite struct `Clip.BlockQuote.Element Tests` {}"
            let test: Path::Path = "Tests/Fixture Tests/Clip.BlockQuote.Element Tests.swift"
            return Self(
                "path name grammar",
                statement: "Directory names use the spaced Nest.Name form, and file names are the declared type's dotted Nest.Name path.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "directory",
                        "directory '‹segment›' contains concatenated ‹noun› ‹words› — directory names use the spaced Nest.Name form "
                            + "(e.g. `Rule Architecture CLI`); rename the directory"
                    ),
                    .init(
                        "snapshot directory",
                        "snapshot-reference directory '‹segment›' uses a noncanonical spelling — rename the directory to `.snapshots`"
                    ),
                    .init(
                        "file name",
                        "file name segment '‹segment›' in '‹basename›.swift' is a concatenated compound — file names are the declared "
                            + "type's dotted Nest.Name path (e.g. `Rule.Architecture.CLI.swift`); rename the file"
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "the directories below Sources/ and Tests/ and the name of each file that declares a type; documentation "
                        + "catalogues, standard library names and a test file named for its source file are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach("concatenated directory", at: "Sources/RuleArchitectureCLI/Command.swift", command),
                    .passes("spaced directory", at: "Sources/Rule Architecture CLI/Command.swift", command),
                    .passes("out of surface", at: "Plugins/BadPluginName/Plugin.swift", command),
                    .passes("file named after its escaped type path", at: "Sources/ISO 8825/ISO.8825.EncodingRules.swift", escaped),
                    .passes(
                        "file named after an escaped test suite",
                        at: "Tests/ISO 8825 Tests/ISO.8824.GeneralizedTime Tests.swift",
                        "enum `ISO.8824.GeneralizedTime Tests` {}"
                    ),
                    judgedByFileName(
                        "file not named after its escaped type path",
                        at: "Sources/ISO 8825/ISO.8825.EncodingRules.Parser.swift",
                        escaped
                    ),
                    .passes("standard library type", at: "Tests/Random Tests/Swift.RandomNumberGenerator Tests.swift", "struct Fixture {}"),
                    judgedByFileName(
                        "compound type file",
                        at: "Sources/Handshake/ClientHello.Error.swift",
                        "extension ClientHello { enum Error {} }"
                    ),
                    .passes(
                        "test file named for its source file",
                        at: Lint.Place(
                            test,
                            beside: Lint.Place.Surroundings(
                                files: ["Sources/Fixture/Clip.BlockQuote.Element.swift": "extension Clip.BlockQuote {}"]
                            )
                        ),
                        element
                    ),
                    judgedByFileName(
                        "test file named for no source file",
                        at: Lint.Place(test, beside: Lint.Place.Surroundings(files: ["Sources/Fixture/Clip.swift": "public enum Clip {}"])),
                        element
                    ),
                ]
            )
        }
    }
#endif
