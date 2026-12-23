#if Command
    internal import Package_Manager
    package import Package_Manager_Model
    internal import Product_Macro
    package import Rule

    extension Rule.Composition {
        @Memberwise
        package struct Departure: Swift.Sendable, Swift.Equatable {
            package var member: Package.Name
            package var state: Result.State
            package var detail: Swift.String
        }
    }
#endif
