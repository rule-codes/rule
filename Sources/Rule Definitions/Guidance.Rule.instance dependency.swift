#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `instance dependency`: Self {
            Self(
                "instance dependency",
                statement: "an instance holds one owner's or one jurisdiction's values for a product, and only a host repository composes it.",
                reason: nil,
                basis: .judgement("R9"),
                fix: nil,
                applies: .packageFile,
                check: .detector(
                    sees: "the dependencies of a manifest whose identity opens with a code of two or three letters and a full stop; a "
                        + "host and an instance's own product are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "in a product",
                        at: "Package.swift",
                        #"""
                        let package = Package(name: "census", dependencies: [
                            .package(url: "https://github.com/rule-law/nl.census", branch: "main"),
                        ], targets: [.target(name: "Census")])
                        """#
                    ),
                    .passes(
                        "an instance names its product, a host its instances",
                        at: "Package.swift",
                        #"""
                        let package = Package(name: "nl.census", dependencies: [
                            .package(url: "https://github.com/rule-codes/census", branch: "main"),
                            .package(url: "https://github.com/rule-codes/rule.codes", branch: "main"),
                        ], targets: [.target(name: "NL Census")])
                        """#
                    ),
                    .passes(
                        "a host composes instances",
                        at: "Package.swift",
                        #"""
                        let package = Package(name: "rule-law-host", dependencies: [
                            .package(url: "https://github.com/rule-law/nl.census", branch: "main"),
                        ], targets: [.executableTarget(name: "Rule Law Host")])
                        """#
                    ),
                ]
            )
        }
    }
#endif
