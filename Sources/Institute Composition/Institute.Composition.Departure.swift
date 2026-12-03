public import Institute_Model
public import Package_Manager

extension Institute.Composition {
    /// A member the composition leaves out, and the result it gets: `excepted` when another member declares one of
    /// its target names, `notbuilt` when it depends on a member that is left out.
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
