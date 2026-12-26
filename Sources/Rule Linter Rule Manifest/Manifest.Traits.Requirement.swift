#if Command
    package import Package
    import Product_Macro

    extension Manifest.Traits {
        @Memberwise
        package struct Requirement: Sendable, Equatable {
            package let product: Package::Package.Product.Name
            package let target: Swift::String
            package let traits: Swift::Set<Swift::String>
            package let isNamed: Swift::Bool
        }
    }

    extension Manifest.Traits.Requirement {
        package func isMet(by named: Swift::Set<Swift::String>) -> Swift::Bool {
            isNamed || !traits.isDisjoint(with: named)
        }
    }
#endif
