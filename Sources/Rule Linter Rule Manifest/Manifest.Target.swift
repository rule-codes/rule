#if Command
    package import SwiftSyntax

    extension Manifest {
        package struct Target {
            package var name: Swift::String = ""
            package var kind: Kind = .target
            package var explicitPath: Swift::String?
            package var dependencies: [Dependency] = []
            package var uncompiled: [Swift::String] = []
            package var position: AbsolutePosition = AbsolutePosition(utf8Offset: 0)
        }
    }
#endif
