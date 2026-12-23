#if Command
    package import SwiftSyntax

    extension Manifest.Facts {
        package struct Declaration: Sendable {
            package let path: [Swift::String]
            package let key: Swift::String
            package let kind: Kind
            package let isPublic: Swift::Bool
            package let position: AbsolutePosition
        }
    }
#endif
