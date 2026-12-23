#if Command
    package import Rule

    extension Rule.Index {
        package struct Occurrence: Hashable, Sendable {
            package let symbol: Symbol
            package let roles: Role
            package let line: Swift.Int
            package let relations: [Relation]

            package init(symbol: Symbol, roles: Role, line: Swift.Int, relations: [Relation] = []) {
                self.symbol = symbol
                self.roles = roles
                self.line = line
                self.relations = relations
            }
        }
    }
#endif
