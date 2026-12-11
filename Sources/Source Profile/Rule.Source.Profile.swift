extension Rule.Source {
    public struct Profile: Equatable, Sendable {

        public let revision: Swift.String
        public let engines: [Engine]

        public init(revision: Swift.String, engines: [Engine]) {
            self.revision = revision
            self.engines = engines.sorted { $0.id.token < $1.id.token }
        }
    }
}

extension Rule.Source.Profile {
    public static let schema = 2

    public var digest: Digest {
        let bytes = json.serialize(keys: true ? .sorted : .preserved).utf8.map(Byte.init(_:))
        return Digest(NIST.FIPS.`180`.`4`.SHA256.digest(bytes).hex)
    }
}

extension Rule.Source.Profile: JSON.Coded {

    public static var coder: Coder { Coder() }
}
