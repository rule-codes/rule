package import Path

extension Rule.Source.Profile.Engine {
    package struct Configuration: Equatable, Sendable {
        package let digest: Rule::Rule.Source.Profile.Digest
        package let path: Path::Path

        package init(
            digest: Rule::Rule.Source.Profile.Digest,
            path: Path::Path
        ) {
            self.digest = digest
            self.path = path
        }
    }
}
