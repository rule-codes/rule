internal import JSON_Macros

extension Rule.Source {
    @Coded
    package struct Artifact: Hashable, Sendable {
        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository as Git lists it, with / on every platform, compared whole and written to the report's JSON; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
        package let path: Swift.String
        package let kind: Kind
        package let purpose: Purpose
        package let provenance: Provenance
        package let digest: Digest

        package init(
            // swift-linter:disable:next raw concept
            // REASON: a path inside the repository as Git lists it, with / on every platform, compared whole and written to the report's JSON; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
            path: Swift.String,
            kind: Kind,
            purpose: Purpose,
            provenance: Provenance,
            digest: Digest
        ) {
            self.path = path
            self.kind = kind
            self.purpose = purpose
            self.provenance = provenance
            self.digest = digest
        }
    }
}
