internal import Rule

extension Rule.Counted {
    package struct Refusal: Swift.Error, Sendable, Hashable {
        package let declaration: Swift.String
        package let reason: Swift.String
        package let detail: Swift.String?

        package init(declaration: Swift.String, reason: Swift.String, detail: Swift.String? = nil) {
            self.declaration = declaration
            self.reason = reason
            self.detail = detail
        }
    }
}

extension Rule.Counted.Refusal {
    package static let same = "its call is the same as another declaration's, and no standard type tells them apart"
}
