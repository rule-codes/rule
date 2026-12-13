package import Command
import Process
package import Rule
import Rule_Fork

extension Rule.Application.Fork {
    // UNFROZEN: the command will gain options.
    package struct Closure: Sendable, Command::Command.`Protocol` {
        package var upstream: Swift.String
        package var inventory: Swift.String

        package init(upstream: Swift.String = "", inventory: Swift.String = "") {
            self.upstream = upstream
            self.inventory = inventory
        }
    }
}

extension Rule.Application.Fork.Closure {
    package static var configuration: Command::Command.Configuration {
        .init(
            name: "closure",
            abstract: "Print the upstream packages that must be forked before an upstream, bottom-up.",
            discussion: """
                The upstream is a repository's address, or owner/name on GitHub. The command reads the \
                Package.swift on the default branch of the upstream and of each package beneath it, as text: \
                every `.package(url:)` counts, also one appended under a condition. Each package is printed once, \
                after every package beneath it, with what needs it: library when a path of targets that are not \
                tests reaches it, tests otherwise. A package is marked forked when rule.codes' inventory holds its \
                fork, rule-forks/<owner>-<name>; not forked when rule.codes never forks it (swift-syntax, \
                swift-foundation, swift-testing, swift-docc and swift-docc-plugin), and then what lies beneath it \
                is not read; and to fork otherwise. A package whose manifest cannot be read is to fork, and what \
                lies beneath it is not known. The exit status is 0 when nothing is left to fork, 1 otherwise.
                """
        )
    }

    package static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(
                \.inventory,
                name: .long(.literal("inventory")),
                placeholder: "path",
                help: .init(abstract: Rule.Inventory.help)
            )
            Command::Command.Positional<Self, Swift.String>(
                \.upstream,
                name: "upstream",
                placeholder: "upstream",
                help: .init(abstract: "The upstream: a repository's address, or owner/name on GitHub.")
            )
        }
    }

    package mutating func run() async throws(Rule::Rule.Error) {
        guard let upstream = Rule::Rule.Fork.Closure.Upstream(self.upstream) else {
            throw .configuration("cannot read the upstream \(self.upstream); expected owner/name or a repository's address")
        }
        let inventory = try await Rule.Inventory.obtain(self.inventory)
        let closure = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
            Rule::Rule.Fork.Closure(
                upstream: upstream,
                manifest: Self.manifest(of:),
                fork: { inventory[$0.fork]?.kind == "fork" ? $0.fork : nil }
            )
        }
        print(closure.report)
        Process.Exit.normal(closure.wanted.isEmpty ? 0 : 1)
    }
}

extension Rule.Application.Fork.Closure {
    static func manifest(of upstream: Rule::Rule.Fork.Closure.Upstream) -> Swift.String? {
        let location: Swift.String
        if upstream.address.contains("github.com") {
            location = "https://raw.githubusercontent.com/\(upstream.repository)/HEAD/Package.swift"
        } else if upstream.address.hasPrefix("https://") {
            location = "\(upstream.address)/raw/HEAD/Package.swift"
        } else {
            return nil
        }
        let output: Process.Output
        do throws(Process.Error) {
            output = try Process.Spawn.run(
                .init(
                    executable: "curl",
                    arguments: ["--fail", "--silent", "--location", "--max-time", "60", location],
                    stdout: .pipe,
                    stderr: .pipe
                )
            )
        } catch {
            return nil
        }
        guard case .exited(0) = output.status else { return nil }
        return Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
    }
}
