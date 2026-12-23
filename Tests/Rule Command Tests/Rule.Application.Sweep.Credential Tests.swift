#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Credential {
        @Suite struct Test {
            @Test
            func `get on github.com answers rule-codes and rule-works with their owner's variable`() {
                let request = ["protocol=https", "host=github.com", "path=rule-works/census.git"]
                #expect(Rule.Application.Sweep.Credential.variable(action: "get", request: request) == "MACOS_READ_RULE_WORKS")
                #expect(Rule.Application.Sweep.Credential.variable(action: "get", request: ["host=github.com", "path=rule-codes/x"]) == "MACOS_READ_RULE_CODES")
            }

            @Test
            func `another owner, host or action is not answered`() {
                #expect(Rule.Application.Sweep.Credential.variable(action: "get", request: ["host=github.com", "path=pointfreeco/x"]) == nil)
                #expect(Rule.Application.Sweep.Credential.variable(action: "get", request: ["host=example.com", "path=rule-codes/x"]) == nil)
                #expect(Rule.Application.Sweep.Credential.variable(action: "store", request: ["host=github.com", "path=rule-codes/x"]) == nil)
            }
        }
    }
#endif
