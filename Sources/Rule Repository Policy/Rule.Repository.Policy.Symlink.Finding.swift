public import Git
public import Rule

extension Rule.Repository.Policy.Symlink {
    public struct Finding: Sendable, Hashable {
        public let path: Git.Path

        public init(path: Git.Path) {
            self.path = path
        }
    }
}
