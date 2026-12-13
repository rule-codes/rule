package import Rule

extension Rule.Counted {
    package enum Scratch {}
}

extension Rule.Counted.Scratch {
    package static func test(_ target: Swift.String) -> Swift.String { "\(target) Allocations" }

    package static func written(_ relative: Swift.String) -> Swift.String {
        let parts = relative.split(separator: "/").map(Swift.String.init)
        return (["Written"] + parts.dropLast() + [(["Written"] + parts).joined(separator: " ")]).joined(separator: "/")
    }

    package static func manifest(
        package: Swift.String,
        libraries: [Rule.Counted.Manifest.Library],
        traits: [Swift.String] = []
    ) -> Swift.String {
        let targets = libraries.map { library in
            let settings =
                library.settings.isEmpty
                ? ""
                : (["\n            swiftSettings: ["] + library.settings.map { "                \($0)," } + ["            ],"])
                    .joined(separator: "\n")
            return """
                        .testTarget(
                            name: "\(test(library.target))",
                            dependencies: [
                                .product(name: "\(library.product)", package: "\(package)"),
                                .product(name: "Benchmark", package: "benchmark"),
                                .product(name: "Apple Darwin", package: "apple-darwin", condition: .when(platforms: [.macOS])),
                                .product(name: "Apple Darwin Memory", package: "apple-darwin", condition: .when(platforms: [.macOS])),
                                .product(name: "Linux Kernel", package: "linux-kernel", condition: .when(platforms: [.linux])),
                                .product(name: "Linux Kernel Memory Standard", package: "linux-kernel", condition: .when(platforms: [.linux])),
                            ],\(settings)
                        ),
                """
        }
        let counted = ["benchmark", "apple-darwin", "linux-kernel"].filter { $0 != package } + [package]
        let enabled = traits.isEmpty ? "" : ", traits: [" + traits.map { "\"\($0)\"" }.joined(separator: ", ") + "]"
        let dependencies = counted.sorted().map {
            "        .package(url: \"https://github.com/rule-codes/\($0)\", branch: \"main\"\($0 == package ? enabled : "")),"
        }
        return """
            // swift-tools-version: 6.4

            import PackageDescription

            let package = Package(
                name: "\(package)-allocations",
                platforms: [.macOS(.v27)],
                dependencies: [
            \(dependencies.joined(separator: "\n"))
                ],
                targets: [
            \(targets.joined(separator: "\n"))
                ],
                swiftLanguageModes: [.v6]
            )

            """
    }
}
