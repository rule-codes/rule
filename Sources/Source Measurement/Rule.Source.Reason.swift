internal import JSON_Macros

extension Rule.Source {
    @Coded
    package struct Reason: Swift.Error, Hashable, Sendable {
        package let code: Swift.String
        package let detail: Swift.String

        package init(code: Swift.String, detail: Swift.String) {
            self.code = code
            self.detail = detail
        }
    }
}
