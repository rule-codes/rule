package import Command
import Console
import Git
import JSON
import Process
package import Rule
import Rule_Sweep

extension Rule.Application.Sweep {
    // UNFROZEN: the command will gain options.
    package struct Expectations: Sendable, Command::Command.`Protocol` {
        package var checkout: Swift.String
        package var start: Swift.String
        package var end: Swift.String
        package var output: Swift.String

        package init(checkout: Swift.String = "", start: Swift.String = "", end: Swift.String = "", output: Swift.String = "") {
            self.checkout = checkout
            self.start = start
            self.end = end
            self.output = output
        }
    }
}

extension Rule.Application.Sweep.Expectations {
    package static var configuration: Command::Command.Configuration {
        .init(
            name: "expectations",
            abstract: "Name each test expectation that the commits of a range remove or loosen, and whether each commit's message names it.",
            discussion: """
                For each commit after <start> up to and with <end> in the checkout, merges left out, it finds a \
                removed #expect or #require, a removed @Test function or @Suite, a new .disabled trait or \
                withKnownIssue, a wider tolerance (accuracy:, tolerance:, absoluteTolerance:, relativeTolerance:) \
                and a changed or removed reference file under __Snapshots__, in Swift files under a folder whose \
                name ends in Tests. A line moved or edited in place is no finding. Each finding is one line of JSON: \
                commit, file, line, kind, test, and named, which says whether the message names the test or its \
                file. A shallow checkout first fetches its history from origin. The lines go to --output, or else \
                to standard output. The exit status is 0 when they are written, 2 when the history could not be read.
                """
        )
    }

    package static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(\.output, name: .long(.literal("output")), placeholder: "file", help: .init(abstract: "The file to write the findings to (default: standard output)."))
            Command::Command.Positional<Self, Swift.String>(\.checkout, name: "checkout", placeholder: "checkout", help: .init(abstract: "The repository's checkout."))
            Command::Command.Positional<Self, Swift.String>(\.start, name: "start", placeholder: "start", help: .init(abstract: "The commit before the range."))
            Command::Command.Positional<Self, Swift.String>(\.end, name: "end", placeholder: "end", help: .init(abstract: "The last commit of the range."))
        }
    }

    package mutating func run() async throws(Rule::Rule.Error) {
        do throws(Rule::Rule.Error) {
            let findings = try Self.findings(in: checkout, after: start, through: end)
            let lines = findings.map { $0.json.serialize() + "\n" }.joined()
            if output.isEmpty {
                print(lines, terminator: "")
            } else {
                try Rule.Application.Compose.write(lines, at: output)
            }
        } catch {
            Console.Output.error("rule codes sweep expectations: \(error)\n")
            Process.Exit.normal(2)
        }
    }

    static func findings(
        in checkout: Swift.String,
        after start: Swift.String,
        through end: Swift.String
    ) throws(Rule::Rule.Error) -> [Rule::Rule.Sweep.Expectations.Finding] {
        let directory = try Rule.Application.Compose.path(checkout)
        guard let first = Git.Object.ID(rawValue: start) else { throw .repository("\(start) is not a commit") }
        guard let last = Git.Object.ID(rawValue: end) else { throw .repository("\(end) is not a commit") }
        do throws(Git.Client.Error) {
            let client = Git.Client()
            if try client.shallow(at: directory) { try client.unshallow("origin", at: directory) }
            return try Rule::Rule.Sweep.Expectations.findings(in: directory, after: first, through: last, client: client)
        } catch {
            throw .repository("cannot read the commits of \(checkout) after \(start) through \(end): \(error)")
        }
    }
}
