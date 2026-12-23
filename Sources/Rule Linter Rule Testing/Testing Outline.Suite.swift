#if Command
    internal import SwiftSyntax

    extension `Testing Outline` {
        struct Suite {
            let names: [Swift::String]
            let top: Swift::Bool
            let marked: Swift::Bool
            let position: AbsolutePosition
        }
    }

    extension `Testing Outline`.Suite {
        var name: Swift::String { names.last ?? "" }
    }
#endif
