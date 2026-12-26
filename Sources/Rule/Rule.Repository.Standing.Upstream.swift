import Product_Macro

extension Rule.Repository.Standing {
    @Memberwise
    public struct Upstream: Swift.Sendable, Swift.Equatable {
        public var declarations: Swift.Set<Swift.String> = []
        public var renamed: Swift.Set<Swift.String> = []
        public var unexposed: Swift.Set<Swift.String> = []
        public var stored: Swift.Set<Swift.String> = []
        public var imports: [Swift.String: Swift.Set<Swift.String>] = [:]
        public var targets: Swift.Set<Swift.String> = []
        public var requirements: Swift.Set<Swift.String> = []
        public var inherits: [Swift.String: Swift.Set<Swift.String>] = [:]
        public var locks: Swift.Set<Swift.String> = []
        public var parameters: Swift.Set<Swift.String> = []
        public var files: Swift.Set<Swift.String> = []
        public var kept: Swift.Set<Swift.String> = []
    }
}
