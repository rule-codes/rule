#if Command
    import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Rename {

        struct Missing: Swift.Error {
            let index: Swift.Int
        }
    }
#endif
