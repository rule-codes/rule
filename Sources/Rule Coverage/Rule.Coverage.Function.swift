#if Command
    package import Rule

    extension Rule.Coverage {
        package struct Function: Sendable, Hashable {
            package let target: Swift.String
            package let mangled: Swift.String
            package var name: Swift.String
            package let file: Swift.String
            package let line: Swift.Int
            package let column: Swift.Int
            package let count: Swift.Int
            package var exception: Rule.Coverage.Exception?

            package init(
                target: Swift.String,
                mangled: Swift.String,
                name: Swift.String? = nil,
                file: Swift.String,
                line: Swift.Int,
                column: Swift.Int = 1,
                count: Swift.Int
            ) {
                self.target = target
                self.mangled = mangled
                self.name = name ?? mangled
                self.file = file
                self.line = line
                self.column = column
                self.count = count
            }
        }
    }

    extension Rule.Coverage.Function {
        package static func generated(_ file: Swift.String) -> Swift.Bool {
            file.split(separator: "/").dropLast().contains("Generated")
        }

        package var generated: Swift.Bool { Self.generated(file) }
    }
#endif
