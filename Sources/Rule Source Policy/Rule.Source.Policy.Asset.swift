#if Command
    package import Rule
    package import Source_Profile

    extension Rule.Source.Policy {
        package struct Asset: Sendable, Equatable {
            package let name: Swift.String
            package let digest: Rule::Rule.Source.Profile.Digest
            package let origin: Origin

            package init(
                name: Swift.String,
                digest: Rule::Rule.Source.Profile.Digest,
                origin: Origin
            ) {
                precondition(!name.isEmpty)
                self.name = name
                self.digest = digest
                self.origin = origin
            }
        }
    }
#endif
