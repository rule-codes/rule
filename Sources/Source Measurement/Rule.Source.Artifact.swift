package import Git
internal import Git_JSON
internal import JSON_Macros

extension Rule.Source {
    @Coded
    package struct Artifact: Hashable, Sendable {
        package let path: Git.Path
        package let kind: Kind
        package let purpose: Purpose
        package let provenance: Provenance
        package let digest: Digest

        package init(
            path: Git.Path,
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
