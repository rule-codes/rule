#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Devices {
        @Suite struct Test {
            @Test
            func `the platforms are written as a JSON array`() {
                let checked = Rule.Application.Sweep.Devices.line(repositories: "a b", platforms: "ios  tvos")
                #expect(checked.line == #"platforms=["ios","tvos"]"# + "\n")
            }

            @Test
            func `an unknown platform or no repository is refused`() {
                #expect(Rule.Application.Sweep.Devices.line(repositories: "a", platforms: "ios macos").refused == "macos is none of ios, tvos, watchos and visionos")
                #expect(Rule.Application.Sweep.Devices.line(repositories: "  ", platforms: "ios").refused == "name at least one repository")
            }
        }
    }
#endif
