#if Command
    extension Rule.Source.Artifact.Provenance {
        package struct Owner: Hashable, Sendable {
            package let identity: Swift.String

            package init(_ identity: Swift.String) {
                self.identity = identity
            }
        }
    }

    extension Rule.Source.Artifact.Provenance.Owner: JSON.Coded {

        package static var coder: Coder { Coder() }
    }
#endif
