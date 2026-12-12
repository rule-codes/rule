public import Rule

extension Rule.Counted {
    public struct Refusal: Swift.Error, Sendable, Hashable {
        public let declaration: Swift.String
        public let reason: Swift.String
        public let detail: Swift.String?

        public init(declaration: Swift.String, reason: Swift.String, detail: Swift.String? = nil) {
            self.declaration = declaration
            self.reason = reason
            self.detail = detail
        }
    }
}

extension Rule.Counted.Refusal {
    public static let same = "its call is the same as another declaration's, and no standard type tells them apart"
}
