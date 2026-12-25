#if Command
    package import Rule
    internal import Package

    extension Rule.Counted {
        package enum Scratch {}
    }

    extension Rule.Counted.Scratch {
        package static let measuring = ["benchmark", "apple-darwin", "linux-kernel"]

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
            location: Swift.String? = nil,
            checkout: Swift.String? = nil,
            products: [Swift.String: [Swift.String]] = [:],
            foreign: [Swift.String: [(product: Swift.String, location: Swift.String)]] = [:]
        ) -> Swift.String {
            let identity = Self.identity(of: location ?? checkout ?? package)
            let supported = support.map { "\n                .product(name: \"\($0)\", package: \"\(identity)\")," }.joined()
            let targets = libraries.map { library in
                let taken = (products[library.target] ?? []).filter { $0 != "\(library.product)" && !support.contains($0) }
                let others =
                    taken.map { "\n                .product(name: \"\($0)\", package: \"\(identity)\")," }.joined()
                    + (foreign[library.target] ?? []).map {
                        "\n                .product(name: \"\($0.product)\", package: \"\(Self.identity(of: $0.location))\"),"
                    }.joined()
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
            let enabled = traits.isEmpty ? "" : ", traits: [" + traits.map { "\"\($0)\"" }.joined(separator: ", ") + "]"
            let named =
                if let location {
                    ".package(url: \"\(location)\", branch: \"main\"\(enabled))"
                } else if let checkout {
                    ".package(path: \"\(checkout)\"\(enabled))"
                } else {
                    ".package(url: \"https://github.com/rule-codes/\(package)\", branch: \"main\"\(enabled))"
                }
            let counted = Self.measuring.filter { $0 != identity }.map { ($0, ".package(url: \"https://github.com/rule-codes/\($0)\", branch: \"main\")") } + [(identity, named)]
            var declared: Swift.Set<Swift.String> = Swift.Set(counted.map(\.0))
            let others = foreign.values.joined().map(\.location).sorted().compactMap { url in
                declared.insert(Self.identity(of: url)).inserted ? (Self.identity(of: url), ".package(url: \"\(url)\", branch: \"main\")") : nil
            }
            let dependencies = (counted + others).sorted { $0.0 < $1.0 }.map { "        \($0.1)," }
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
            let byModule = Dictionary(grouping: libraries) { Package::Package.Module(of: $0.target).name }
            for library in libraries {
                guard let modules = imported[library.target] else { continue }
                let taken = modules.flatMap { byModule[$0] ?? [] }.filter { $0.target != library.target }.map { "\($0.product)" }
                if !taken.isEmpty { products[library.target] = Swift.Array(Swift.Set(taken)).sorted() }
            }
            return products
        }

        package static func identity(of location: Swift.String) -> Swift.String {
            let name = (location.split(separator: "/").last.map(Swift.String.init) ?? location).lowercased()
            return name.hasSuffix(".git") ? Swift.String(name.dropLast(4)) : name
        }

        package static func location(ofRemote remote: Swift.String) -> Swift.String? {
            var text = Swift.Substring(remote.filter { !$0.isWhitespace })
            while text.hasSuffix("/") { text = text.dropLast() }
            if text.hasSuffix(".git") { text = text.dropLast(4) }
            let parts = text.split(whereSeparator: { $0 == "/" || $0 == ":" })
            guard parts.count >= 2, let repository = parts.last, !repository.isEmpty else { return nil }
            return "https://github.com/\(parts[parts.count - 2])/\(repository)"
        }

        package static func edit(
            package: Swift.String,
            checkout: Swift.String,
            scratch: Swift.String
        ) -> (
            unedit: [Swift.String], edit: [Swift.String]
        ) {
            (
                ["swift", "package", "--package-path", scratch, "unedit", "--force", package],
                ["swift", "package", "--package-path", scratch, "edit", package, "--path", checkout]
            )
        }
    }
#endif
