#if Command
    package import Command
    import Console
    import Git
    import Git_Client
    import JSON
    import Process
    import Process_Current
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
                    For each commit after <start> up to and with <end> in the checkout, merges left out, it parses the \
                    tests before and after, in Swift files under a folder whose name ends in Tests, and matches them by \
                    what they refer to and by their body. It finds an expectation or an argument that is gone \
                    (expectation), a test that is gone with all of its expectations (test), an expectation that now \
                    asks less (loosened: a part for the whole, a bound for an equality, any error for a named one), an \
                    expected value that changed while the declarations the test refers to did not (value), a wider \
                    tolerance, a new .disabled trait or withKnownIssue, and a changed or removed reference file under \
                    __Snapshots__. A rename, a move, a split, a merge and a reformat are no findings, nor is a test \
                    that went with the declaration it tests, nor what a later commit of the range put back. Each \
                    finding is one line of JSON: commit, file, line, kind, test, and named, which says whether the \
                    message names the test or its file. The line is the one before the commit for what is gone, and \
                    the one after it for the rest. A shallow checkout first fetches its history from origin. The lines \
                    go to --output, or else to standard output. The exit status is 0 when they are written, 2 when the \
                    history could not be read.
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
                let findings = try Self.reading(in: checkout, after: start, through: end).findings()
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

        static func reading(
            in checkout: Swift.String,
            after start: Swift.String,
            through end: Swift.String
        ) throws(Rule::Rule.Error) -> Rule::Rule.Sweep.Expectations.Reading {
            let directory = try Rule.Application.Compose.path(checkout)
            guard let first = Git.Object.ID(rawValue: start) else { throw .repository("\(start) is not a commit") }
            guard let last = Git.Object.ID(rawValue: end) else { throw .repository("\(end) is not a commit") }
            do throws(Git.Client.Error) {
                let client = Git.Client()
                if try client.shallow(at: directory) { try client.unshallow("origin", at: directory) }
                return try Rule::Rule.Sweep.Expectations.reading(in: directory, after: first, through: last, client: client)
            } catch {
                throw .repository("cannot read the commits of \(checkout) after \(start) through \(end): \(error)")
            }
        }
    }
#endif
