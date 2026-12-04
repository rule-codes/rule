public import Rule_Model

extension Rule.Repository.Policy.BrokenSymlink {
    public enum Error: Swift.Error, Sendable, Equatable {
        case unreadableRoot(String)
        case unreadablePath(String)
    }
}
