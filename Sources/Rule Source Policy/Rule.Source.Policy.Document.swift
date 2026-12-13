internal import Byte
internal import FIPS_180_4
package import Rule
package import Source_Profile

extension Rule.Source.Policy {
    package struct Document: Equatable, Sendable {
        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository as Git lists it, with / on every platform, compared whole and written to the report's JSON; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
        package let path: Swift.String
        package let contents: Swift.String
        package let digest: Rule::Rule.Source.Profile.Digest
        package let schema: Swift.String

        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository as Git lists it, with / on every platform, compared whole and written to the report's JSON; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
        package init(path: Swift.String, contents: Swift.String, schema: Swift.String) {
            self.path = path
            self.contents = contents
            self.schema = schema
            self.digest = .init(
                NIST.FIPS.`180`.`4`.SHA256.digest(contents.utf8.map(Byte.init(_:))).hex
            )
        }
    }
}
