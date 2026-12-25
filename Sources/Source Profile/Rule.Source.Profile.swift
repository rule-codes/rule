#if Command
    package import Version

    extension Rule.Source {
        package struct Profile: Equatable, Sendable {

            package let revision: Version.Opaque
            package let engines: [Engine]

            package init(revision: Version.Opaque, engines: [Engine]) {
                self.revision = revision
                self.engines = engines.sorted { $0.id.token < $1.id.token }
            }
        }
    }

    extension Rule.Source.Profile {
        package static let schema = 2

        package var digest: Digest {
            let bytes = Self.serialize(self).serialize(keys: true ? .sorted : .preserved).utf8.map(Byte.init(_:))
            return Digest(NIST.FIPS.`180-4`.SHA256.digest(bytes).hex)
        }
    }

    extension Rule.Source.Profile: JSON.Coded {

        package static var coder: Coder { Coder() }
    }
#endif
