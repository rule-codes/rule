/// The packages a product's root never links outside its test targets, by SwiftPM identity: database drivers, NIO
/// and HTTP servers, and a UI architecture library. http-server is heavy only through its Hummingbird bridge.
package let productHeavyPackages: Swift::Set<Swift::String> = [
    "grdb", "grdb.swift", "sqlite", "postgresql", "postgres-nio", "postgres-kit", "mysql-nio", "redis",
    "swift-nio", "swift-nio-ssl", "swift-nio-http2", "swift-nio-extras", "swift-nio-transport-services",
    "swift-nio-ssh", "hummingbird", "hummingbird-auth", "hummingbird-websocket", "hummingbird-postgres",
    "async-http-client", "vapor", "swift-composable-architecture",
]

/// Whether the product `name` of `package` is heavy.
package func productIsHeavy(_ name: Swift::String, of package: Swift::String) -> Swift::Bool {
    let identity = package.lowercased()
    if productHeavyPackages.contains(identity) { return true }
    return identity == "http-server" && name.contains("Hummingbird")
}
