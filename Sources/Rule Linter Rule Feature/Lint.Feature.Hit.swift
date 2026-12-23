#if Command
    package import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Linter_Rule_View
    package import SwiftSyntax

    extension Lint.Feature {
        package struct Hit {
            package let node: Syntax
            package let kind: Kind
            package let detail: Swift::String
        }
    }
#endif
