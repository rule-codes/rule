internal import JSON
public import Rule

extension Rule.Composition.Plan {
    public struct Node: Swift.Sendable, Swift.Equatable {
        public var name: Swift.String
        public var kind: Rule.Kind?
        public var files: Swift.Int
        public var dependencies: [Swift.String]
        public var sha: Swift.String
        public var platforms: [Swift.String]
        public var target: Swift.String

        public init(
            name: Swift.String,
            kind: Rule.Kind?,
            files: Swift.Int,
            dependencies: [Swift.String],
            sha: Swift.String = "",
            platforms: [Swift.String] = [],
            target: Swift.String = ""
        ) {
            self.name = name
            self.kind = kind
            self.files = files
            self.dependencies = dependencies
            self.sha = sha
            self.platforms = platforms
            self.target = target
        }
    }
}
