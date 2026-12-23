#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `nested package`: Self {
            Self(
                "nested package",
                statement: "a package nested in a product's repository is a leaf: it exists only for a heavy set, and its folder "
                    + "and package are named for the repository plus `-app`, `-server`, `-film` or `-cli`.",
                reason: nil,
                basis: .judgement("R3"),
                fix: nil,
                cases: [
                    .init(
                        "nothing heavy",
                        "a package nested in a product's repository is a leaf: it exists only for a heavy set, and its folder and "
                            + "package are named for the repository plus `-app`, `-server`, `-film` or `-cli`. `‹package›` links no heavy "
                            + "package; fold its targets into the root, or remove the leaf."
                    ),
                    .init(
                        "folder of a named root",
                        "a package nested in a product's repository is a leaf: it exists only for a heavy set, and its folder and "
                            + "package are named for the repository plus `-app`, `-server`, `-film` or `-cli`. The folder `‹folder›` holds "
                            + "the package `‹package›`; name both `‹repository›-app`, `-server`, `-film` or `-cli`."
                    ),
                    .init(
                        "folder of an unnamed root",
                        "a package nested in a product's repository is a leaf: it exists only for a heavy set, and its folder and "
                            + "package are named for the repository plus `-app`, `-server`, `-film` or `-cli`. The folder `‹folder›` holds "
                            + "the package `‹package›`; name both the repository's name plus `-app`, `-server`, `-film` or `-cli`."
                    ),
                    .init(
                        "leaf of a named root",
                        "a package nested in a product's repository is a leaf: it exists only for a heavy set, and its folder and "
                            + "package are named for the repository plus `-app`, `-server`, `-film` or `-cli`. The leaf is the package "
                            + "`‹package›`; name both `‹repository›-app`, `-server`, `-film` or `-cli`."
                    ),
                    .init(
                        "leaf of an unnamed root",
                        "a package nested in a product's repository is a leaf: it exists only for a heavy set, and its folder and "
                            + "package are named for the repository plus `-app`, `-server`, `-film` or `-cli`. The leaf is the package "
                            + "`‹package›`; name both the repository's name plus `-app`, `-server`, `-film` or `-cli`."
                    ),
                    .init(
                        "dependent of the root",
                        citing: ["R6"],
                        "a leaf names no repository that depends on its root, and so no second product. `‹dependency›` depends on "
                            + "`‹repository›`; compose the two in a host repository (`<organisation>-host`), which links both roots."
                    ),
                ],
                applies: .manifestFile,
                check: .detector(
                    sees: "a leaf's manifest, for a heavy package it links, its name and folder, and a dependency whose "
                        + "checkout depends on the leaf's root; root manifests are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "with no heavy package",
                        at: "census-app/Package.swift",
                        "let package = Package(name: \"census-app\", dependencies: [.package(name: \"census\", "
                            + "path: \"..\")], targets: [.target(name: \"Census App\", dependencies: ["
                            + ".product(name: \"Census\", package: \"census\")])])"
                    ),
                    .breach(
                        "named for another repository",
                        at: "law-server/Package.swift",
                        "let package = Package(name: \"law-server\", dependencies: [.package(name: \"census\", "
                            + "path: \"..\"), .package(url: \"https://github.com/rule-codes/postgresql\", branch: \"main\")], "
                            + "targets: [.target(name: \"Census Server\", dependencies: ["
                            + ".product(name: \"PostgreSQL\", package: \"postgresql\")])])"
                    ),
                    .passes(
                        "server leaf",
                        at: "census-server/Package.swift",
                        "let package = Package(name: \"census-server\", dependencies: [.package(name: \"census\", "
                            + "path: \"..\"), .package(url: \"https://github.com/rule-codes/postgresql\", branch: \"main\")], "
                            + "targets: [.target(name: \"Census Server\", dependencies: ["
                            + ".product(name: \"PostgreSQL\", package: \"postgresql\")])])"
                    ),
                    .breach(
                        "linted on its own",
                        at: "Package.swift",
                        count: 2,
                        "let package = Package(name: \"wrong-name\", dependencies: [.package(name: \"census\", "
                            + "path: \"..\")], targets: [.target(name: \"Census App\", dependencies: ["
                            + ".product(name: \"Census\", package: \"census\")])])"
                    ),
                    .outside(
                        "root manifest",
                        at: "Package.swift",
                        "let package = Package(name: \"census\", targets: [.target(name: \"Census\")])"
                    ),
                ]
            )
        }
    }
#endif
