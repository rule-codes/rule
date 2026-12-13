package import Rule

extension Rule.Readme.Interface {
    package struct Module: Sendable, Hashable {
        package let name: Swift.String
        package let symbols: [Symbol]

        package init(name: Swift.String, symbols: [Symbol]) {
            self.name = name
            self.symbols = symbols
        }
    }
}
