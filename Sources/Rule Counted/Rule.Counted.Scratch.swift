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
        traits: [Swift.String] = [],
        support: [Swift.String] = [],
        checkout: Swift.String? = nil,
        products: [Swift.String: [Swift.String]] = [:]
    ) -> Swift.String {
        let identity = checkout.map { Self.identity(ofCheckout: $0) } ?? package
        let supported = support.map { "\n                .product(name: \"\($0)\", package: \"\(identity)\")," }.joined()
        let targets = libraries.map { library in
            let taken = (products[library.target] ?? []).filter { $0 != library.product && !support.contains($0) }
            let others = taken.map { "\n                .product(name: \"\($0)\", package: \"\(identity)\")," }.joined()
            let settings =
                library.settings.isEmpty
                ? ""
                : (["\n            swiftSettings: ["] + library.settings.map { "                \($0)," } + ["            ],"])
                    .joined(separator: "\n")
            return """
                        .testTarget(
                            name: "\(test(library.target))",
                            dependencies: [
                                .product(name: "\(library.product)", package: "\(identity)"),\(others)\(supported)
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
        let dependencies = counted.sorted().map { name in
            guard name == package else { return "        .package(url: \"https://github.com/rule-codes/\(name)\", branch: \"main\")," }
            if let checkout { return "        .package(path: \"\(checkout)\"\(enabled))," }
            return "        .package(url: \"https://github.com/rule-codes/\(name)\", branch: \"main\"\(enabled)),"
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

    package static func products(
        _ libraries: [Rule.Counted.Manifest.Library],
        imported: [Swift.String: Swift.Set<Swift.String>]
    ) -> [Swift.String: [Swift.String]] {
        var products: [Swift.String: [Swift.String]] = [:]
        let byModule = Dictionary(grouping: libraries) { Self.module($0.target) }
        for library in libraries {
            guard let modules = imported[library.target] else { continue }
            let taken = modules.flatMap { byModule[$0] ?? [] }.filter { $0.target != library.target }.map(\.product)
            if !taken.isEmpty { products[library.target] = Swift.Array(Swift.Set(taken)).sorted() }
        }
        return products
    }

    package static func module(_ target: Swift.String) -> Swift.String {
        Swift.String(target.map { $0.isLetter || $0.isNumber ? $0 : "_" })
    }

    package static func identity(ofCheckout checkout: Swift.String) -> Swift.String {
        (checkout.split(separator: "/").last.map(Swift.String.init) ?? checkout).lowercased()
    }
}
