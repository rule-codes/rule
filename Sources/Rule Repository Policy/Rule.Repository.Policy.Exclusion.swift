#if Command
    public import Rule

    extension Rule.Repository.Policy {
        public enum Exclusion: String, Codable, Equatable, Sendable {
            case deniedOwner = "denied-owner"
            case notPublic = "not-public"
            case archived
            case disabled
            case fork
            case empty
            case missingRootManifest = "missing-root-manifest"
            case rootManifestNotFile = "root-manifest-not-file"
        }
    }
#endif
