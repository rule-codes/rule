public import Git
public import Package_Manager
public import Package_Manager_Model
public import Rule

extension Rule.Repository.Policy.Branch {
    public struct Finding: Swift.Sendable, Swift.Hashable {
        public let document: Swift.String
        public let url: Package.Manifest.Dependency.Location
        public let branch: Git.Branch

        public init(document: Swift.String, url: Package.Manifest.Dependency.Location, branch: Git.Branch) {
            self.document = document
            self.url = url
            self.branch = branch
        }
    }
}
