package import SwiftSyntax

extension Manifest.Graph {
    /// A `.package(...)` declaration of the manifest.
    package struct Dependency: Sendable {
        /// SwiftPM's identity: the last component of the address or path, lowercased, without `.git`.
        package let identity: Swift::String
        /// The `name:` the declaration gives, lowercased, when it gives one.
        package let name: Swift::String?
        /// The `path:` of a local dependency, as written.
        package let path: Swift::String?
        /// Whether the declaration asks for traits.
        package let traits: Swift::Bool
        /// The traits the declaration asks for by name: a string, or the name of a `.trait(name:condition:)`.
        package let requested: Swift::Set<Swift::String>
        package let position: AbsolutePosition
    }
}
