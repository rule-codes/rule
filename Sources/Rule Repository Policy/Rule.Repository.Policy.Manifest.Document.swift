internal import GitHub
internal import Package_Manager
public import Rule

extension Rule.Repository.Policy.Manifest {
    public struct Document: Sendable, Equatable {
        public let name: String
        public let source: String

        public init(name: String, source: String) {
            self.name = name
            self.source = source
        }
    }
}
