#if Command
    internal import Byte
    internal import NIST_FIPS_180_4
    internal import Rule
    import Rule_Break

    extension Rule.Break {
        var key: Swift.String {
            Swift.String(NIST.FIPS.`180-4`.SHA256.digest(bound.utf8.map(Byte.init(_:))).hex.prefix(16))
        }
    }
#endif
