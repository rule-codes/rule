#if Command
    import Compiler
    import Compiler_Symbol_Graph
    import Rule
    import Rule_Index
    import Text

    extension Rule.Required.Package {
        struct Declared {
            let symbol: Compiler.Symbol
            let file: Swift.String
            let line: Swift.Int
        }
    }
#endif
