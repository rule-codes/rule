#if Command
    package import Rule

    extension Rule.Required {
        package struct Span: Hashable, Sendable {
            package let name: Swift.String
            package let line: Swift.Int
            package let lines: Swift.ClosedRange<Swift.Int>
            package let role: Role
            package let expects: Swift.Bool
            package let refuses: Swift.Bool
            package let compares: Swift.Bool
            package let body: Body?

            package init(
                name: Swift.String,
                line: Swift.Int,
                lines: Swift.ClosedRange<Swift.Int>,
                role: Role,
                expects: Swift.Bool = false,
                refuses: Swift.Bool = false,
                compares: Swift.Bool = false,
                body: Body? = nil
            ) {
                self.name = name
                self.line = line
                self.lines = lines
                self.role = role
                self.expects = expects
                self.refuses = refuses
                self.compares = compares
                self.body = body
            }
        }
    }
#endif
