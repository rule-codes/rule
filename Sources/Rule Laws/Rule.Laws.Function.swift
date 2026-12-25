#if Command
    package import Git
    import Product_Macro
    package import Rule
    package import Rule_Coverage

    extension Rule.Laws {
        @Memberwise
        package struct Function: Sendable, Hashable {
            package let name: Swift.String
            package let file: Git.Path
            @Default(0)
            package let line: Swift.Int
            @Default(nil)
            package let body: Rule.Coverage.Position?
            package var protocols: [Swift.String] = []
        }
    }

    extension Rule.Laws.Function {
        package func count(in measured: [Rule.Coverage.Function]) -> Swift.Int? {
            measured.filter { $0.file == file.description && $0.line == body?.line && $0.column == body?.column }.map(\.count).max()
        }
    }
#endif
