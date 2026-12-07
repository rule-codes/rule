package import SwiftSyntax

extension Manifest.Graph {
    package struct Product: Sendable {
        package let name: Swift::String
        package let targets: [Swift::String]
        package let position: AbsolutePosition
        /// Whether the product is a library declared with `type: .dynamic`.
        package var dynamic: Swift::Bool = false
    }
}
