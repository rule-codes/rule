#if Command
    package import Git
    internal import Lint
    internal import Lint_Place
    package import Path
    package import SwiftSyntax

    extension Lint.Seam.Manifest {

        package struct Package: Sendable {
            package var identity: Swift::String
            package var url: Git::Git.Remote.Location?
            package var path: Path::Path?
            package var node: Syntax
        }
    }
#endif
