internal import Institute_Linter_Rule_Manifest

/// The packages a product's root never links outside its test targets, by SwiftPM identity: database drivers, NIO
/// and HTTP servers, and a UI architecture library. Every package of the `swift-nio` and `hummingbird` families is
/// heavy too. http-server is heavy only through its Hummingbird bridge.
package let productHeavyPackages: Swift::Set<Swift::String> = [
    "grdb", "grdb.swift", "sqlite", "postgresql", "postgres-nio", "postgres-kit", "mysql-nio", "redis",
    "async-http-client", "vapor", "swift-composable-architecture",
]

/// Whether the package `identity` is heavy whichever of its products a target links.
package func productIsHeavyPackage(_ identity: Swift::String) -> Swift::Bool {
    let identity = identity.lowercased()
    return productHeavyPackages.contains(identity) || identity.hasPrefix("swift-nio") || identity.hasPrefix("hummingbird")
}

/// Whether the product `name` of `package` is heavy.
package func productIsHeavy(_ name: Swift::String, of package: Swift::String) -> Swift::Bool {
    if productIsHeavyPackage(package) { return true }
    return package.lowercased() == "http-server" && name.contains("Hummingbird")
}

/// Whether `name` names a Test Support target or product: `Test Support` or `… Test Support`.
package func productIsTestSupport(_ name: Swift::String) -> Swift::Bool {
    name == "Test Support" || name.hasSuffix(" Test Support")
}

/// Whether a manifest is a leaf's: nested in a folder of the linted repository, or naming its root by
/// `path: ".."`, as a leaf does when it is linted on its own and its manifest is the linted package's.
internal func productManifestIsLeaf(nested: Swift::Bool, _ graph: ManifestGraph) -> Swift::Bool {
    nested || graph.dependencies.contains { $0.path == ".." }
}
