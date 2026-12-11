internal import JSON_Macros

extension Rule.Source {
    @Coded
    public struct Artifact: Hashable, Sendable {
        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository as Git lists it, with / on every platform, compared whole and written to the report's JSON; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
        public let path: Swift.String
        public let kind: Kind
        public let purpose: Purpose
        public let provenance: Provenance
        public let digest: Digest

        public init(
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
