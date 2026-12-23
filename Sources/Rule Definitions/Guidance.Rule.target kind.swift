#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `target kind`: Self {
            let statement =
                "a library package holds library targets and their tests, plus only a C target named `… Shims` with no logic, "
                + "a dynamic library product where the mechanism needs one, and an executable target as a test fixture that no "
                + "product vends."
            return Self(
                "target kind",
                statement: statement,
                reason: nil,
                basis: .judgement("I6"),
                fix: nil,
                cases: [
                    .init(
                        "dynamic library",
                        "\(statement) `‹name›` is a dynamic library. Where the mechanism needs one, state the reason among the README's "
                            + "laws and suppress this finding with it; otherwise drop `type: .dynamic`."
                    ),
                    .init(
                        "executable product",
                        "\(statement) The product `‹name›` vends an executable; a tool people run is its own package. Keep a fixture "
                            + "executable without a product."
                    ),
                ],
                applies: .manifest,
                check: .detector(
                    sees: "the targets and products of a library package's manifest; a tool package, and a package that depends on the "
                        + "one at `..`, are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "c target not named shims",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner\"])], targets: ["
                            + ".target(name: \"Owner\", dependencies: [\"COwner\"]), "
                            + ".target(name: \"COwner\", publicHeadersPath: \"include\")])"
                    ),
                    .breach(
                        "dynamic library product",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", type: .dynamic, targets: [\"Owner\"])], targets: ["
                            + ".target(name: \"Owner\")])"
                    ),
                    .breach(
                        "vended executable",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                            + ".executable(name: \"owner\", targets: [\"Owner Tool\"])], targets: ["
                            + ".target(name: \"Owner\"), .executableTarget(name: \"Owner Tool\", dependencies: [\"Owner\"])])"
                    ),
                    .passes(
                        "shims and a fixture executable",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner\"])], targets: ["
                            + ".target(name: \"Owner\", dependencies: [\"Owner Shims\"]), "
                            + ".target(name: \"Owner Shims\", publicHeadersPath: \"include\"), "
                            + ".executableTarget(name: \"Owner Fixture\"), "
                            + ".testTarget(name: \"Owner Tests\", dependencies: [\"Owner\", \"Owner Fixture\"])])"
                    ),
                    .outside(
                        "tool package",
                        at: "Package.swift",
                        "let package = Package(name: \"owner-tool\", products: ["
                            + ".executable(name: \"owner\", targets: [\"Owner Tool\"])], targets: ["
                            + ".executableTarget(name: \"Owner Tool\")])"
                    ),
                    .outside(
                        "product leaf",
                        at: "Package.swift",
                        "let package = Package(name: \"census-server\", products: ["
                            + ".library(name: \"Census Server\", targets: [\"Census Server\"]), "
                            + ".executable(name: \"census\", targets: [\"census-server\"])], dependencies: ["
                            + ".package(name: \"census\", path: \"..\")], targets: [.target(name: \"Census Server\"), "
                            + ".executableTarget(name: \"census-server\")])"
                    ),
                    .outside(
                        "outside manifest",
                        at: "Sources/Fixture/Fixture.swift",
                        "let product = Product.library(name: \"Owner\", type: .dynamic, targets: [\"Owner\"])"
                    ),
                ]
            )
        }
    }
#endif
