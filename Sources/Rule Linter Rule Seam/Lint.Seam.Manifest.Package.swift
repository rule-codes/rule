#if Command
    internal import Lint
    internal import Lint_Place
    package import SwiftSyntax

    extension Lint.Seam.Manifest {

        package struct Package: Sendable {
            package var identity: Swift::String
            package var url: Swift::String?
            package var path: Swift::String?
            package var node: Syntax
        }
    }
#endif
