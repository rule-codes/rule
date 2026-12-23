#if Command
    package import Rule
    package import Source_Profile

    extension Rule.Source.Policy.Asset {
        package enum Origin: Sendable, Equatable {
            case release(base: Swift.String)
            case releaseArchive(
                base: Swift.String,
                archive: Swift.String,
                digest: Rule::Rule.Source.Profile.Digest,
                member: Swift.String
            )
            case xcode(
                application: Swift.String,
                version: Swift.String,
                relativePath: Swift.String
            )
            case toolchain(
                release: Swift.String,
                distribution: Swift.String,
                executable: Swift.String
            )
        }
    }
#endif
