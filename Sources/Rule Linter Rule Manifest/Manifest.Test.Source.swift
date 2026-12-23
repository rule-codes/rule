#if Command
    extension Manifest.Test {
        package struct Source: Sendable, Equatable {
            package let folders: [Swift::String]
            package let stem: Swift::String
        }
    }
#endif
