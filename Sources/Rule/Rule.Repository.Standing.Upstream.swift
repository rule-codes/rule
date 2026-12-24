extension Rule.Repository.Standing {
    public struct Upstream: Swift.Sendable, Swift.Equatable {
        public var declarations: Swift.Set<Swift.String>
        public var renamed: Swift.Set<Swift.String>
        public var imports: [Swift.String: Swift.Set<Swift.String>]
        public var targets: Swift.Set<Swift.String>
        public var requirements: Swift.Set<Swift.String>
        public var inherits: [Swift.String: Swift.Set<Swift.String>]
        public var locks: Swift.Set<Swift.String>
        public var parameters: Swift.Set<Swift.String>
        public var files: Swift.Set<Swift.String>

        public init(
            declarations: Swift.Set<Swift.String> = [],
            renamed: Swift.Set<Swift.String> = [],
            imports: [Swift.String: Swift.Set<Swift.String>] = [:],
            targets: Swift.Set<Swift.String> = [],
            requirements: Swift.Set<Swift.String> = [],
            inherits: [Swift.String: Swift.Set<Swift.String>] = [:],
            locks: Swift.Set<Swift.String> = [],
            parameters: Swift.Set<Swift.String> = [],
            files: Swift.Set<Swift.String> = []
        ) {
            self.declarations = declarations
            self.renamed = renamed
            self.imports = imports
            self.targets = targets
            self.requirements = requirements
            self.inherits = inherits
            self.locks = locks
            self.parameters = parameters
            self.files = files
        }
    }
}
