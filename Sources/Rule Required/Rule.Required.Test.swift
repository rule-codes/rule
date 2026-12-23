#if Command
    package import Rule

    extension Rule.Required {
        package struct Test: Hashable, Sendable {
            package let name: Swift.String
            package let file: Swift.String
            package let line: Swift.Int
            package let uses: Swift.Set<Swift.String>
            package let writes: Swift.Set<Swift.String>
            package let words: Swift.Set<Swift.String>
            package let expects: Swift.Bool
            package let refuses: Swift.Bool
            package let compares: Swift.Bool
            package let body: Body?

            package init(
                name: Swift.String,
                file: Swift.String,
                line: Swift.Int,
                uses: Swift.Set<Swift.String>,
                writes: Swift.Set<Swift.String> = [],
                words: Swift.Set<Swift.String> = [],
                expects: Swift.Bool = true,
                refuses: Swift.Bool = false,
                compares: Swift.Bool = false,
                body: Body? = nil
            ) {
                self.name = name
                self.file = file
                self.line = line
                self.uses = uses
                self.writes = writes
                self.words = words
                self.expects = expects
                self.refuses = refuses
                self.compares = compares
                self.body = body
            }
        }
    }
#endif
