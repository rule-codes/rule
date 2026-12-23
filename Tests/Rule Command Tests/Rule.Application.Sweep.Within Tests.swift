#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Within {
        @Suite struct Test {
            @Test
            func `the program gets its variables and mounts, and not the host's network`() {
                let within = Rule.Application.Sweep.Within(image: "swift:6.4", packages: ["gh"], environment: ["GH_TOKEN"], mounts: ["cache:/root/.cache"])
                let command = within.container.docker(folder: "/w", program: "/w/out/census", owner: "1:2", arguments: ["read", "--jobs", "4"])
                #expect(command.prefix(5) == ["docker", "run", "--rm", "-e", "GH_TOKEN"])
                #expect(!command.contains("--network"))
                #expect(command.contains("/w/cache:/root/.cache"))
                #expect(command.suffix(4) == ["/w/out/census", "read", "--jobs", "4"])
                #expect(command.contains { $0.contains("install -y -qq libsqlite3-dev gh ") })
            }
        }
    }
#endif
