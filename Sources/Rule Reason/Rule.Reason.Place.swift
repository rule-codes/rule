#if Command
    internal import Byte
    internal import NIST_FIPS_180_4
    internal import Product_Macro
    package import Rule

    extension Rule.Reason {
        @Memberwise
        package struct Place: Sendable, Hashable {
            package let name: Swift.String
            package let digest: Rule.Reason.Digest
        }
    }

    extension Rule.Reason.Place {
        package init(_ parts: [Swift.String], code: [Swift.String]) {
            let bytes = code.joined(separator: "\u{0}").utf8.map(Byte.init(_:))
            self.init(
                name: parts.filter { !$0.isEmpty }.joined(separator: " "),
                digest: .init(Swift.String(NIST.FIPS.`180-4`.SHA256.digest(bytes).hex.prefix(16)))
            )
        }
    }
#endif
