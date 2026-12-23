#if Command
    package import SwiftSyntax

    extension Manifest.Graph {
        package struct Target: Sendable {
            package let name: Swift::String
            package let kind: Kind
            package let path: Swift::String?
            package let position: AbsolutePosition
            package var edges: [Edge]
            package var c: Swift::Bool = false
        }
    }

    extension Manifest.Graph.Target {
        package var directory: Swift::String {
            path ?? ((kind == .test ? "Tests/" : "Sources/") + name)
        }
    }
#endif
