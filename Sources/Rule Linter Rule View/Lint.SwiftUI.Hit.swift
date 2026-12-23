#if Command
    public import Lint_Place
    public import SwiftSyntax

    extension Lint.SwiftUI {

        public struct Hit {
            public let node: Syntax
            public let kind: Kind
            public let detail: Swift::String
        }
    }
#endif
