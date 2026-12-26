#if Manifest
    package import SwiftSyntax

    extension Manifest.Graph {
        package struct Edge: Sendable {
            package var reference: Reference
            package let traits: [Swift::String]
            package let position: AbsolutePosition
        }
    }

    extension Manifest.Graph.Edge {
        package var gated: Swift::Bool { !traits.isEmpty }
    }
#endif
