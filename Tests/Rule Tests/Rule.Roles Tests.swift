#if Command
    import Git
    import Rule
    import Testing

    extension Rule.Roles {
        @Suite struct Test {
            @Test func `each role names its holder`() throws {
                let document = """
                    {"roles": [
                      {"role": "kernel", "stated": null, "holder": "rule-codes/kernel", "class": "composition", "others": []},
                      {"role": "darwin", "holder": "rule-codes/darwin", "others": [{"repository": "rule-codes/apple-darwin"}]},
                      {"role": "orphan", "holder": null}
                    ]}
                    """
                let roles = try Rule.Roles(Swift.Array(document.utf8))
                #expect(roles.holder(of: "kernel") == .init(owner: "rule-codes", name: "kernel"))
                #expect(roles.holder(of: "darwin") == .init(owner: "rule-codes", name: "darwin"))
                #expect(roles.holder(of: "orphan") == nil)
                #expect(roles.holder(of: "socket") == nil)
            }

            @Test func `a document without roles is refused`() {
                #expect(throws: Rule.Error.self) { try Rule.Roles(Swift.Array(#"{"placement": []}"#.utf8)) }
            }
        }
    }
#endif
