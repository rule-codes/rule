public import Rule_Model

extension Rule.Counted {
    /// The package the counted calls are built and run in, outside the package they count.
    ///
    /// It names the counted package by its GitHub URL (rule-codes/Issues#116: one address, so the graph loads),
    /// so it counts the package's pushed head. Each library target gets a test target `<target> Allocations` with
    /// one suite; nothing of it is written into the counted package.
    public enum Scratch {
        /// The test target that counts `target`.
        public static func test(_ target: Swift.String) -> Swift.String { "\(target) Allocations" }

        /// The manifest of the scratch package for `package`, counting the given libraries.
        public static func manifest(package: Swift.String, libraries: [Manifest.Library]) -> Swift.String {
            let targets = libraries.map { library in
                """
                        .testTarget(
                            name: "\(test(library.target))",
                            dependencies: [
                                .product(name: "\(library.product)", package: "\(package)"),
                                .product(name: "Benchmark", package: "benchmark"),
                                .product(name: "Apple Darwin", package: "apple-darwin", condition: .when(platforms: [.macOS])),
                                .product(name: "Apple Darwin Memory", package: "apple-darwin", condition: .when(platforms: [.macOS])),
                                .product(name: "Linux Kernel", package: "linux-kernel", condition: .when(platforms: [.linux])),
                                .product(name: "Linux Kernel Memory Standard", package: "linux-kernel", condition: .when(platforms: [.linux])),
                            ]
                        ),
                """
            }
            let counted = ["benchmark", "apple-darwin", "linux-kernel"].filter { $0 != package } + [package]
            let dependencies = counted.sorted().map {
                "        .package(url: \"https://github.com/rule-codes/\($0)\", branch: \"main\"),"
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
}
