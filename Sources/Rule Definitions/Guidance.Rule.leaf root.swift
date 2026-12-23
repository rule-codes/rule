#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `leaf root`: Self {
            Self(
                "leaf root",
                statement: "a leaf names its root by path, so it builds against the root of its own checkout.",
                reason: nil,
                basis: .judgement("R4"),
                fix: nil,
                cases: [
                    .init(
                        "named by URL",
                        "a leaf names its root by path, as `.package(name: \"‹root›\", path: \"..\")`, so it builds against the root "
                            + "of its own checkout. `‹name›` names it by URL, `‹url›`; name it by path."
                    )
                ],
                applies: .packageFile,
                check: .detector(
                    sees: "in the manifest of a nested leaf, a dependency by URL whose identity is the name of the leaf's root",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "by url",
                        at: "census-server/Package.swift",
                        #"""
                        let package = Package(name: "census-server", dependencies: [
                            .package(url: "https://github.com/rule-codes/census", branch: "main"),
                        ], targets: [.target(name: "Census Server", dependencies: [.product(name: "Census", package: "census")])])
                        """#
                    ),
                    .passes(
                        "by path",
                        at: "census-server/Package.swift",
                        #"""
                        let package = Package(name: "census-server", dependencies: [.package(name: "census", path: "..")],
                            targets: [.target(name: "Census Server", dependencies: [.product(name: "Census", package: "census")])])
                        """#
                    ),
                    .passes(
                        "a root names others by url",
                        at: "Package.swift",
                        #"let package = Package(name: "census", dependencies: [.package(url: "https://github.com/rule-codes/sql", branch: "#
                            + #""main")])"#
                    ),
                ]
            )
        }
    }
#endif
