public import Rule_Model

extension Rule.Repository.Policy.Manifest {
    public enum Error: Swift.Error, Sendable, Equatable {
        case unreadableRoot(String)
    }
}
