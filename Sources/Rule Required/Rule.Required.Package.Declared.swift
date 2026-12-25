#if Command
    import Git
    import Compiler
    import Compiler_Symbol_Graph
    import Rule
    import Rule_Index
    import Text

    extension Rule.Required.Package {
        struct Declared {
            let symbol: Compiler.Symbol
            let file: Git::Git.Path
            let line: Swift.Int
        }
    }
#endif
