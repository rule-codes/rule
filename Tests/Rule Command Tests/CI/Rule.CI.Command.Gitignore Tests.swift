#if Command
    import Rule
    import Rule_Command
    import Testing

    @testable import Rule_CI_Canon

    enum `Rule.CI.Command.Gitignore Tests` {}

    extension `Rule.CI.Command.Gitignore Tests` {
        @Suite
        struct Test {
            static let terminator = Rule.CI.Canon.Gitignore.terminator
            static let canon =
                "# CANONICAL\n/*\n!/Sources/\n"
                + Rule.CI.Canon.Gitignore.Capability.block
                + "\(terminator)\n"

            @Suite
            struct Unit {
                @Test func `render command parses exact policy inputs`() throws {
                    #expect(
                        try Rule.CI.Command.Gitignore.parse([
                            "render-gitignore", "--canon", "canon.txt", "--target", ".gitignore",
                        ]) == .render(canon: "canon.txt", target: ".gitignore")
                    )
                }

                @Test func `renderer emits only complete canonical bytes`() throws {
                    let rendered = try Rule.CI.Command.Gitignore.render(
                        canon: `Rule.CI.Command.Gitignore Tests`.Test.canon,
                        target: "# tail\n"
                    )
                    #expect(rendered == `Rule.CI.Command.Gitignore Tests`.Test.canon)
                    #expect(!rendered.contains("# tail"))
                }
            }

            @Suite
            struct `Edge Case` {
                @Test func `malformed command refuses before evaluation`() {
                    #expect(
                        throws: Rule.CI.Command.Gitignore.Error
                            .missingRequiredArgument("--canon")
                    ) {
                        _ = try Rule.CI.Command.Gitignore.parse([
                            "render-gitignore", "--target", ".gitignore",
                        ])
                    }
                }
            }
        }
    }
#endif
