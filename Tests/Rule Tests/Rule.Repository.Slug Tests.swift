#if Command
    import Git
    import Rule
    import Testing

    extension Rule.Repository.Slug {
        @Suite struct Test {
            @Test func `owner/name reads as a slug and writes back the same`() {
                let slug = Rule.Repository.Slug("rule-codes/example")
                #expect(slug == Rule.Repository.Slug(owner: "rule-codes", name: "example"))
                #expect(slug?.description == "rule-codes/example")
            }

            @Test(arguments: ["", "example", "rule-codes/", "/example", "rule-codes/example/more"])
            func `a text that is not owner/name is no slug`(text: Swift.String) {
                #expect(Rule.Repository.Slug(text) == nil)
            }
        }
    }
#endif
