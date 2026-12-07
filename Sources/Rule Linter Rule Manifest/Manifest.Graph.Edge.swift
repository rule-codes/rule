package import SwiftSyntax

extension Manifest.Graph {
    package struct Edge: Sendable {
        package var reference: Reference
        /// The traits the edge's condition names; empty when the edge has no trait condition.
        package let traits: [Swift::String]
        package let position: AbsolutePosition
    }
}

extension Manifest.Graph.Edge {
    package var gated: Swift::Bool { !traits.isEmpty }
}
