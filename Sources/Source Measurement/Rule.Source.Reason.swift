internal import JSON_Macros

extension Rule.Source {
    @Coded
    public struct Reason: Swift.Error, Hashable, Sendable {
        public let code: Swift.String
        public let detail: Swift.String

        public init(code: Swift.String, detail: Swift.String) {
            self.code = code
            self.detail = detail
        }
    }
}
