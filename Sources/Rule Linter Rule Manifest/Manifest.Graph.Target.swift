package import SwiftSyntax

extension Manifest.Graph {
    package struct Target: Sendable {
        package let name: Swift::String
        package let kind: Kind
        package let path: Swift::String?
        package let position: AbsolutePosition
        package var edges: [Edge]
        /// Whether the manifest declares the target as C: a system library, or a target with `publicHeadersPath`,
        /// `cSettings` or `cxxSettings`.
        package var c: Swift::Bool = false
    }
}

extension Manifest.Graph.Target {
    /// The folder of the target's sources, relative to the package root.
    package var directory: Swift::String {
        path ?? ((kind == .test ? "Tests/" : "Sources/") + name)
    }
}
