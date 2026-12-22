package import Rule

extension Rule.Index {
    package struct Relation: Hashable, Sendable {
        package let roles: Role
        package let symbol: Symbol

        package init(roles: Role, symbol: Symbol) {
            self.roles = roles
            self.symbol = symbol
        }
    }
}
