#if Command
    package import Git
    internal import JSON
    package import Rule

    extension Rule.Composition.Plan {
        package struct Node: Swift.Sendable, Swift.Equatable {
            package var name: Swift.String
            package var kind: Rule.Kind?
            package var files: Swift.Int
            package var dependencies: [Swift.String]
            package var sha: Git::Git.Object.ID?
            package var platforms: [Swift.String]
            package var target: Swift.String
            package var content: Swift.String
            package var nested: [Swift.String]
            package var outside: [Swift.String]

            package init(
                name: Swift.String,
                kind: Rule.Kind?,
                files: Swift.Int,
                dependencies: [Swift.String],
                sha: Git::Git.Object.ID? = nil,
                platforms: [Swift.String] = [],
                target: Swift.String = "",
                content: Swift.String = "",
                nested: [Swift.String] = [],
                outside: [Swift.String] = []
            ) {
                self.name = name
                self.kind = kind
                self.files = files
                self.dependencies = dependencies
                self.sha = sha
                self.platforms = platforms
                self.target = target
                self.content = content
                self.nested = nested
                self.outside = outside
            }
        }
    }
#endif
