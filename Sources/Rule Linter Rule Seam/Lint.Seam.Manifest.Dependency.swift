#if Command
    internal import Lint
    internal import Lint_Place
    package import SwiftSyntax

    extension Lint.Seam.Manifest {

        package struct Dependency: Sendable {
            package var name: Swift::String
            package var package: Swift::String?
            package var node: Syntax
        }
    }
#endif
