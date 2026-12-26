#if Manifest
    package import File_System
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

    extension Manifest.Graph.Target {
        package var directory: File.Directory? {
            (path ?? Path::Path(checking: (kind == .test ? "Tests/" : "Sources/") + name)).map { File.Directory($0) }
        }
    }
#endif
