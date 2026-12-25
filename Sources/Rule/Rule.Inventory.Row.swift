public import Cardinal
import Product_Macro

extension Rule.Inventory {
    @Memberwise
    public struct Row: Swift.Sendable, Swift.Equatable {
        public let repository: Rule.Repository.Slug
        @Default("")
        public let owner: Swift.String
        @Default("public")
        public let visibility: Swift.String
        @Default(false)
        public let archived: Swift.Bool
        @Default(nil)
        public let kind: Swift.String?
        @Default(nil)
        public let description: Swift.String?
        @Default(nil)
        public let readme: Swift.String?
        @Default([])
        public let platforms: [Swift.String]
        @Default(nil)
        public let embeddedTarget: Swift.String?
        @Default(nil)
        public let upstream: Swift.String?
        @Default(nil)
        public let matches: Swift.String?
        @Default(nil)
        public let baseline: Swift.String?
        @Default(nil)
        public let ci: Swift.String?
        @Default(nil)
        public let depth: Cardinal?
        @Default(nil)
        public let vendor: Swift.String?
        @Default(nil)
        public let clash: Swift.String?
        @Default([])
        public let later: [Later]
        @Default(false)
        public let platform: Swift.Bool
        @Default(nil)
        public let layer: Rule.Repository.Layer?
    }
}

extension Rule.Inventory.Row {
    public var published: Swift.Bool { visibility == "public" }
}
