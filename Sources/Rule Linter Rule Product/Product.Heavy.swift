#if Command
    internal import Path
    internal import Rule_Linter_Rule_Manifest

    package let productHeavyPackages: Swift::Set<Swift::String> = [
        "grdb", "grdb.swift", "sqlite", "postgresql", "postgres-nio", "postgres-kit", "mysql-nio", "redis",
        "async-http-client", "vapor", "swift-composable-architecture",
    ]

    internal func productIsHeavyPackage(_ identity: Swift::String) -> Swift::Bool {
        let identity = identity.lowercased()
        return productHeavyPackages.contains(identity) || identity.hasPrefix("swift-nio") || identity.hasPrefix("hummingbird")
    }

    internal func productIsHeavy(_ name: Swift::String, of package: Swift::String) -> Swift::Bool {
        if productIsHeavyPackage(package) { return true }
        return package.lowercased() == "http-server" && name.contains("Hummingbird")
    }

    internal func productIsTestSupport(_ name: Swift::String) -> Swift::Bool {
        name == "Test Support" || name.hasSuffix(" Test Support")
    }

    internal func productManifestIsLeaf(nested: Swift::Bool, _ graph: Manifest.Graph) -> Swift::Bool {
        nested || graph.dependencies.contains { $0.path == ".." }
    }
#endif
