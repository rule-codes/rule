internal import JSON
public import Rule
internal import Rule_Composition

extension Rule.Sweep.Groups {
    public struct Exception: Swift.Sendable, Swift.Equatable {
        public var name: Swift.String
        public var detail: Swift.String

        public init(name: Swift.String, detail: Swift.String) {
            self.name = name
            self.detail = detail
        }
    }
}
