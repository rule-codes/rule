#if Command
    extension Rule.Source.Artifact {
        package struct Schema: Hashable, Sendable {
            package let token: Swift.String

            package init(_ token: Swift.String) {
                self.token = token
            }
        }
    }

    extension Rule.Source.Artifact.Schema: JSON.Coded {

        package static var coder: Coder { Coder() }
    }
#endif
