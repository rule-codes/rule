#if Command
    internal import Byte
    package import Git
    internal import NIST_FIPS_180_4
    package import Rule
    package import Source_Profile

    extension Rule.Source.Policy {
        package struct Document: Equatable, Sendable {
            package let path: Git.Path
            package let contents: Swift.String
            package let digest: Rule::Rule.Source.Profile.Digest
            package let schema: Swift.String

            package init(path: Git.Path, contents: Swift.String, schema: Swift.String) {
                self.path = path
                self.contents = contents
                self.schema = schema
                self.digest = .init(
                    NIST.FIPS.`180-4`.SHA256.digest(contents.utf8.map(Byte.init(_:))).hex
                )
            }
        }
    }
#endif
