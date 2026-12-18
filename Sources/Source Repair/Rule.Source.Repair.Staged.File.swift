package import Git
extension Rule.Source.Repair.Staged {
    package struct File: Hashable, Sendable {
        package let path: Git.Path
        package let contents: [UInt8]?

        package init(path: Git.Path, contents: [UInt8]?) {
            self.path = path
            self.contents = contents
        }
    }
}
