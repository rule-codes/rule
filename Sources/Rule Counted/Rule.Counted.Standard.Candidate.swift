public import Rule_Model

extension Rule.Counted.Standard {
    /// A concrete type a generic parameter can be given. `Element` in `Array<Element>` is chosen in turn.
    struct Candidate: Equatable {
        let spelled: Swift.String
        let protocols: Swift.Set<Swift.String>
        let associated: [Swift.String: Swift.String]
    }
}
