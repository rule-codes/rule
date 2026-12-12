public import Package_Manager
public import Rule

extension Rule.Composition {
    public struct Departure: Swift.Sendable, Swift.Equatable {
        public var member: Package.Name
        public var state: Result.State
        public var detail: Swift.String

        public init(member: Package.Name, state: Result.State, detail: Swift.String) {
            self.member = member
            self.state = state
            self.detail = detail
        }
    }
}
