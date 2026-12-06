public import Rule_Model

extension Rule.Repository.Policy {
    /// Repository paths whose symbolic-link targets do not exist.
    public enum BrokenSymlink {}
}
