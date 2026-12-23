#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `file kind`: Self {
            Self(
                "file kind",
                statement: "a package's code is Swift: no script and no Makefile, and C, C++ or Objective-C only in a `… Shims` target.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                applies: .rootManifest,
                check: .detector(
                    sees: "the names of the files of the repository; hidden files, C in a `… Shims` folder or under `Tests`, and the "
                        + "release script of a server or host are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "scripts and stray c",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["Scripts/release.sh", "Makefile", "Sources/Buffer/buffer.c", "README.md"]
                            )
                        ),
                        count: 3,
                        "let package = Package(name: \"buffer\")"
                    ),
                    .passes(
                        "swift and shims",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["README.md", "Sources/Buffer Shims/include/shim.h", "Sources/Buffer Shims/shim.c"]
                            )
                        ),
                        "let package = Package(name: \"buffer\")"
                    ),
                    .breach(
                        "release script of a server",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["delivery-server/release.sh", "delivery-app/release.sh"],
                                packages: ["delivery-server", "delivery-app"]
                            )
                        ),
                        "let package = Package(name: \"delivery\")"
                    ),
                    .passes(
                        "release script of a host",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["release.sh"]
                            )
                        ),
                        "let package = Package(name: \"rule-codes-host\")"
                    ),
                ]
            )
        }
    }
#endif
