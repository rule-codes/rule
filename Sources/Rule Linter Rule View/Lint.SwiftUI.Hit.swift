public import Lint
public import SwiftSyntax
public import Lint_Place

extension Lint.SwiftUI {

    public struct Hit {
        public let node: Syntax
        public let kind: Kind
        public let detail: Swift::String
    }
}
