extension Rule.Source.Subject {
    public struct Binding: Hashable, Sendable {
        public let identity: Swift.String
        public let digest: NIST.FIPS.`180`.`4`.Digest

        public init(identity: Swift.String, digest: NIST.FIPS.`180`.`4`.Digest) {
            self.identity = identity
            self.digest = digest
        }
    }
}

extension Rule.Source.Subject.Binding: JSON.Coded {

    public static var coder: Coder { Coder() }
}
