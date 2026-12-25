#if Command
    package import Git
    import Product_Macro
    package import Rule

    extension Rule.Required {
        @Memberwise
        package struct Test: Hashable, Sendable {
            package let name: Swift.String
            package let file: Git::Git.Path
            package let line: Swift.Int
            package let uses: Swift.Set<Swift.String>
            @Default([])
            package let writes: Swift.Set<Swift.String>
            @Default([])
            package let words: Swift.Set<Swift.String>
            @Default(true)
            package let expects: Swift.Bool
            @Default(false)
            package let refuses: Swift.Bool
            @Default(false)
            package let compares: Swift.Bool
            @Default(nil)
            package let body: Body?
        }
    }
#endif
