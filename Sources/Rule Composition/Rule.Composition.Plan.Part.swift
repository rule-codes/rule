internal import JSON
internal import Rule

extension Rule.Composition.Plan {
    package struct Part: Swift.Sendable, Swift.Equatable {
        package var id: Swift.String
        package var tested: [Swift.String]
        package var members: [Swift.String]
        package var files: Swift.Int

        package init(id: Swift.String, tested: [Swift.String], members: [Swift.String], files: Swift.Int) {
            self.id = id
            self.tested = tested
            self.members = members
            self.files = files
        }
    }
}
