#if Command
    import Rule
    import Rule_Source_Policy
    import Testing

    extension Rule.Source.Policy {
        @Suite
        struct Warnings {
            private let policy = Rule.Source.Policy.current

            @Test
            func `force-try, force-unwrap and early-exit findings are warnings under Tests`() {
                for identifier in ["force_try", "NeverUseForceTry", "NeverForceUnwrap", "UseEarlyExits"] {
                    #expect(policy.reports(warning: identifier, path: "/work/repo/Tests/A Tests/File.swift", root: "/work/repo"))
                    #expect(policy.reports(warning: identifier, path: "Tests/A Tests/File.swift", root: "/work/repo"))
                    #expect(!policy.reports(warning: identifier, path: "/work/repo/Sources/A/File.swift", root: "/work/repo"))
                    #expect(!policy.reports(warning: identifier, path: "/work/repo/Sources/Tests/File.swift", root: "/work/repo"))
                }
            }

            @Test
            func `other rules stay errors under Tests`() {
                #expect(!policy.reports(warning: "no_existential_throws", path: "/work/repo/Tests/File.swift", root: "/work/repo"))
            }
        }
    }
#endif
