#if Command
    internal import Product_Macro
    internal import Rule
    internal import SwiftSyntax

    extension Rule.Source.Surface {
        @Memberwise
        struct Import {
            let module: Swift.String
            let exposed: Swift.Bool
            let node: Syntax
        }
    }
#endif
