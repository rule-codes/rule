#if Command
    extension Rule.Source.Profile {
        package struct Digest: Hashable, Sendable {
            package let hex: Swift.String

            package init(_ hex: Swift.String) {
                self.hex = hex
            }
        }
    }

    extension Rule.Source.Profile.Digest: JSON.Coded {

        package static var coder: Coder { Coder() }
    }
#endif
