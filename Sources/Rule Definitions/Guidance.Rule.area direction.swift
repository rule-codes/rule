#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `area direction`: Self {
            let manifest = """
                let areas = ["Party", "Offering", "Account", "Issue"]
                let package = Package(name: "census", targets: [.target(name: "Census")])
                """
            return Self(
                "area direction",
                statement: "the areas of a product name each other in the direction its manifest declares.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                applies: .shippedTarget,
                check: .detector(
                    sees: "in a file named for an area the manifest lists, a name of an area listed later; the core, tests, "
                        + "types the file declares itself and a product that lists no areas are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "extension of a later area",
                        at: Lint.Place(
                            "Sources/Census/Census.Party+Open.swift",
                            beside: Lint.Place.Surroundings(files: ["Package.swift": manifest])
                        ),
                        "extension Census.Party {\n    func open(_ issue: Census.Issue) {}\n}"
                    ),
                    .breach(
                        "bare later area",
                        at: Lint.Place(
                            "Sources/Census Store/Census.Party+Statuses.swift",
                            beside: Lint.Place.Surroundings(files: ["Package.swift": manifest])
                        ),
                        count: 2,
                        "extension Census.Party {\n    var statuses: [Issue.Status] { Issue.Status.all }\n}"
                    ),
                    .passes(
                        "earlier area and the core",
                        at: Lint.Place(
                            "Sources/Census/Census.Issue+Open.swift",
                            beside: Lint.Place.Surroundings(files: ["Package.swift": manifest])
                        ),
                        "extension Census.Issue {\n    func open(_ party: Census.Party, at instant: Census.Instant) {}\n}"
                    ),
                    .passes(
                        "nested type that shares an area name",
                        at: Lint.Place(
                            "Sources/Census/Census.Party.swift",
                            beside: Lint.Place.Surroundings(files: ["Package.swift": manifest])
                        ),
                        "extension Census.Party {\n    struct Issue {}\n    var last: Issue? { nil }\n}"
                    ),
                    .outside(
                        "file of the core",
                        at: Lint.Place(
                            "Sources/Census/Census.Instant+Issue.swift",
                            beside: Lint.Place.Surroundings(files: ["Package.swift": manifest])
                        ),
                        "extension Census.Instant {\n    var issue: Census.Issue? { nil }\n}"
                    ),
                    .outside(
                        "test target",
                        at: Lint.Place(
                            "Tests/Census Tests/Census.Party Tests.swift",
                            beside: Lint.Place.Surroundings(files: ["Package.swift": manifest])
                        ),
                        "extension Census.Party {\n    var issue: Census.Issue? { nil }\n}"
                    ),
                    .outside(
                        "no areas declared",
                        at: "Sources/Census/Census.Party.swift",
                        "extension Census.Party {\n    var issue: Census.Issue? { nil }\n}"
                    ),
                ]
            )
        }
    }
#endif
