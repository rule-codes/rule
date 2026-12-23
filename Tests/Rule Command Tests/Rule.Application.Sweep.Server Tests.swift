#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Server {
        @Suite struct Test {
            static let errors = [
                ".build/checkouts/iso-9945/Sources/A.swift:3:1: error: x", "Packages/json/Sources/B.swift:1:1: error: y", "Sources/C.swift:2:2: error: z",
            ]

            @Test
            func `an error names the package whose folder holds its file, and the server for its own files`() {
                #expect(Rule.Application.Sweep.Server.failed(Self.errors, product: "host") == ["host", "iso-9945", "json"])
                #expect(Rule.Application.Sweep.Server.failed([], product: "host").isEmpty)
            }

            @Test
            func `the summary names what failed and the heads that were built`() {
                let server = Rule.Application.Sweep.Server(product: "host", sdk: "static", triple: "musl")
                let red = server.summary(isGreen: false, server: "abc", errors: Self.errors, heads: [("json", "123")])
                #expect(red.contains("Red. Packages that fail:\n- host\n- iso-9945\n- json\n"))
                #expect(red.contains("| json | 123 |\n</details>\n"))
                #expect(server.summary(isGreen: false, server: "abc", errors: [], heads: []).contains("- none named in an error; see the log"))
                #expect(server.summary(isGreen: true, server: "abc", errors: [], heads: []).contains("\nGreen.\n"))
            }
        }
    }
#endif
