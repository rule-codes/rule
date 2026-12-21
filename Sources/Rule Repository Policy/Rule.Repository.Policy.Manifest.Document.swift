internal import Package_Manager
internal import Package_Manager_Model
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
