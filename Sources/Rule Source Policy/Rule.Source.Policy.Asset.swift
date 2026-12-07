public import Rule_Model
public import Source_Profile

extension Rule.Source.Policy {
    public struct Asset: Sendable, Equatable {
        public let name: Swift.String
        public let digest: Rule_Model::Rule.Source.Profile.Digest
        public let origin: Origin

        public init(
            name: Swift.String,
            digest: Rule_Model::Rule.Source.Profile.Digest,
            origin: Origin
        ) {
            precondition(!name.isEmpty)
            self.name = name
            self.digest = digest
            self.origin = origin
        }
    }
}
