import Product_Macro

extension Rule.Inventory.Row {
    @Memberwise
    public struct Later: Swift.Sendable, Swift.Equatable {
        public let document: Swift.String
        public let follows: Swift.Bool
        public let reason: Swift.String
    }
}
