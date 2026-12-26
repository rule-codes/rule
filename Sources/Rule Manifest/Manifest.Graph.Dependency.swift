#if Manifest
    package import Git
    package import Path
    package import SwiftSyntax

    extension Manifest.Graph {
        package struct Dependency: Sendable {
            package let identity: Swift::String
            package let location: Git.Remote.Location?
            package let name: Swift::String?
            package let path: Path::Path?
            package let traits: Swift::Bool
            package let requested: Swift::Set<Swift::String>
            package let position: AbsolutePosition
        }
    }
#endif
