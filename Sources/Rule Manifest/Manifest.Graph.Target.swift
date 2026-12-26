#if Manifest
    package import Path
    package import SwiftSyntax

    extension Manifest.Graph {
        package struct Target: Sendable {
            package let name: Swift::String
            package let kind: Kind
            package let path: Path::Path?
            package let position: AbsolutePosition
            package var edges: [Edge]
            package var c: Swift::Bool = false
        }
    }
#endif
