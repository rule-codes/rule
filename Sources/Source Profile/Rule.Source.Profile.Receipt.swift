#if Command
    internal import JSON_Macros

    extension Rule.Source.Profile {
        @Coded
        package struct Receipt: Equatable, Sendable {
            package let profile: Digest
            package let tools: [Engine]

            package init(profile: Digest, tools: [Engine]) {
                self.profile = profile
                self.tools = tools.sorted { $0.id.token < $1.id.token }
            }
        }
    }
#endif
