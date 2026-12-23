#if Command
    package import Rule

    extension Rule {
        package struct Trap: Sendable, Hashable {
            package let kind: Kind
            package let file: Swift.String
            package let line: Swift.Int
            package let column: Swift.Int
            package let code: Swift.String
            package let reason: Swift.String
            package let key: Swift.String

            package init(
                kind: Kind,
                file: Swift.String,
                line: Swift.Int,
                column: Swift.Int,
                code: Swift.String,
                reason: Swift.String,
                key: Swift.String
            ) {
                self.kind = kind
                self.file = file
                self.line = line
                self.column = column
                self.code = code
                self.reason = reason
                self.key = key
            }
        }
    }
#endif
