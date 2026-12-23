#if Command
    extension Rule.Source.Subject {
        package var binding: Binding {
            let bytes = Self.serialize(self).serialize(keys: true ? .sorted : .preserved).utf8.map(Byte.init(_:))
            return .init(identity: identity, digest: NIST.FIPS.`180-4`.SHA256.digest(bytes))
        }
    }
#endif
