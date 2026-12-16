extension Manifest.Traits {
    package struct Requirement: Sendable, Equatable {
        package let product: Swift::String
        package let target: Swift::String
        package let traits: Swift::Set<Swift::String>
        package let isNamed: Swift::Bool

        package init(product: Swift::String, target: Swift::String, traits: Swift::Set<Swift::String>, isNamed: Swift::Bool) {
            self.product = product
            self.target = target
            self.traits = traits
            self.isNamed = isNamed
        }
    }
}

extension Manifest.Traits.Requirement {
    package func isMet(by named: Swift::Set<Swift::String>) -> Swift::Bool {
        isNamed || !traits.isDisjoint(with: named)
    }
}
