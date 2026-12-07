public import Rule_Model

extension Rule.Application.Allocations {
    /// How building and running the scratch package ended.
    enum Settled {
        case ran
        case failed([Swift.String])
    }
}
