#if Command
    package import Path
    package import SwiftSyntax

    extension Manifest {
        package struct Target {
            package var name: Swift::String = ""
            package var kind: Kind = .target
            package var explicitPath: Path::Path?
            package var dependencies: [Dependency] = []
            package var uncompiled: [Swift::String] = []
            package var position: AbsolutePosition = AbsolutePosition(utf8Offset: 0)
        }
    }
#endif
