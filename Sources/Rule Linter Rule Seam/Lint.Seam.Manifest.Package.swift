internal import Lint
package import SwiftSyntax
package import Lint_Place

extension Lint.Seam.Manifest {

    package struct Package: Sendable {
        package var identity: Swift::String
        package var url: Swift::String?
        package var path: Swift::String?
        package var node: Syntax
    }
}
