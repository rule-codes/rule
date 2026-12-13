internal import JSON
internal import Rule
internal import Rule_Composition

extension Rule.Sweep.Groups {
    package struct Exception: Swift.Sendable, Swift.Equatable {
        package var name: Swift.String
        package var detail: Swift.String

        package init(name: Swift.String, detail: Swift.String) {
            self.name = name
            self.detail = detail
        }
    }
}
