#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Idiom.Copy {

        struct Row {
            let first: AbsolutePosition
            let count: Swift::Int
            let origin: Origin
        }
    }

    extension Idiom.Copy.Row {
        var site: Lint.Rule.Site {
            switch origin {
            case .parameter:
                Lint.Rule.Site(at: first, case: "parameters", ["count": "\(count)"])

            case .value(let base):
                Lint.Rule.Site(at: first, case: "value", ["count": "\(count)", "base": "\(base)"])
            }
        }
    }
#endif
