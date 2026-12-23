#if Command
    import Rule
    import Testing

    @testable import Rule_CI_Workflow

    extension Rule.CI.Workflow {
        @Suite
        struct Test {
            static let caller = """
                name: CI

                on:
                  push:
                    branches: [main]
                  pull_request:

                jobs:
                  ci:
                    uses: rule-codes/.github/.github/workflows/swift-ci.yml@main
                    secrets: inherit
                  lint:
                    runs-on: ubuntu-latest
                    steps:
                      - uses: actions/checkout@v6
                """

            @Test func `CRLF document parses as its LF original`() throws {
                let lf = Self.caller
                let crlf = lf.replacing("\n", with: "\r\n")
                let parsed = try Rule.CI.Workflow.YAML.Parser.parse(lf)
                #expect(try Rule.CI.Workflow.YAML.Parser.parse(crlf) == parsed)
                #expect(parsed.mapping?["jobs"]?.mapping != nil)
            }

            @Test func `a lone CR line ending is also normalised`() throws {
                let lf = Self.caller
                let cr = lf.replacing("\n", with: "\r")
                #expect(try Rule.CI.Workflow.YAML.Parser.parse(cr) == Rule.CI.Workflow.YAML.Parser.parse(lf))
            }
        }
    }
#endif
