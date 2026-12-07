import GitHub
import Rule_CI_Model
import Rule_Model
import Testing

@testable import Rule_CI_Workflow

/// Regression coverage for the Windows-only defect
/// (institute-continuous-integration#13): a CRLF-encoded YAML
/// document parsed to a single top-level key.
///
/// Root cause: `Line.scan` split on `"\n"` as a `Character`. Swift's
/// `Character` is an extended grapheme cluster, and CR+LF is itself one
/// grapheme cluster, so `text.split(separator: "\n")` on a CRLF document
/// matches nothing and the whole document collapses into one pseudo-line.
/// This is not Windows-conditional code — it is a Unicode-model fact that
/// fires on any platform whenever the *input bytes* are CRLF, which in
/// practice means every Windows `git checkout` of an LF-committed
/// workflow file (default `core.autocrlf`). Reproduced here on macOS by
/// feeding the parser CRLF text directly, with no Windows machine
/// required.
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
                uses: swift-primitives/.github/.github/workflows/swift-ci.yml@main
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
