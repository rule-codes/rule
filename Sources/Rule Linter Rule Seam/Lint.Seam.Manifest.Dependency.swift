internal import Lint
package import SwiftSyntax
package import Lint_Place

extension Lint.Seam.Manifest {

    package struct Dependency: Sendable {
        package var name: Swift::String
        package var package: Swift::String?
        package var node: Syntax
    }
}
