#if Command
    package import Rule

    extension Rule.Compare.Declaration {
        package struct References: Sendable, Hashable {
            package var types: Swift.Set<Swift.String>
            package var members: Swift.Set<Swift.String>
            package var calls: Swift.Set<Call>

            package init(
                types: Swift.Set<Swift.String> = [],
                members: Swift.Set<Swift.String> = [],
                calls: Swift.Set<Call> = []
            ) {
                self.types = types
                self.members = members
                self.calls = calls
            }
        }
    }
#endif
