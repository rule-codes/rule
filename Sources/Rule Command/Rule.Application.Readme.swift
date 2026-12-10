public import Command
import Console
import File_System
import Process
public import Rule
import Rule_Readme

extension Rule.Application {
    public struct Readme: Sendable, Command::Command.`Protocol` {
        public var repository: Swift.String
        public var inventory: Swift.String
        public var interface: Swift.String
        public var check: Swift.Bool

        public init(repository: Swift.String = "", inventory: Swift.String = "", interface: Swift.String = "", check: Swift.Bool = false) {
            self.repository = repository
            self.inventory = inventory
            self.interface = interface
            self.check = check
        }
    }
}

extension Rule.Application.Readme {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "readme",
            abstract: "Print the package's generated README, or check README.md against it.",
            discussion: """
                Run it in a package directory. The README holds the repository's description and class from \
                rule.codes' inventory, the products, traits and platforms of Package.swift, the types and \
                protocols of the public interface rule.codes records for the repository, and the law functions \
                of its Test Support targets: their public functions whose result names Violation. A repository \
                with no interface record gets no Interface section, and no protocol is judged. --check prints \
                README-GENERATED when README.md is not the generated text, README-PROTOCOL-LAW for a public \
                protocol no law function takes a conformer of, and README-LAW-BULLET for a bullet of README.md's \
                Laws section that no law function states. The exit status is 0 when it printed the README or \
                found nothing, 1 when it found something, and 2 when it could not run.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(
                \.repository,
                name: .long(.literal("repository")),
                placeholder: "owner/name",
                help: .init(abstract: "The repository the package is, as rule.codes names it.")
            )
            Command::Command.Option(
                \.inventory,
                name: .long(.literal("inventory")),
                placeholder: "path",
                help: .init(abstract: Rule.Inventory.help)
            )
            Command::Command.Option(
                \.interface,
                name: .long(.literal("interface")),
                placeholder: "path",
                help: .init(abstract: "A local copy of the interface record (default: fetched from rule.codes).")
            )
            Command::Command.Flag(
                \.check,
                name: .long(.literal("check")),
                help: .init(abstract: "Check README.md against the generated README and the laws.")
            )
        }
    }

    public mutating func run() async throws(Rule::Rule.Error) {
        let code: Swift.Int32
        do throws(Rule::Rule.Error) {
            code = try await outcome()
        } catch {
            Console.Output.error("rule codes readme: \(error)\n")
            code = 2
        }
        Process.Exit.normal(code)
    }

    private func outcome() async throws(Rule::Rule.Error) -> Swift.Int32 {
        guard repository.split(separator: "/").count == 2 else { throw .configuration("give --repository owner/name") }
        let row = try await Rule.Inventory.obtain(inventory)[repository]
        let manifest = Rule::Rule.Readme.Manifest(try Rule.Application.Rename.text(at: Rule.Application.Compose.path("Package.swift")))
        let record = try await Self.record(of: repository, at: interface)
        let interface = try record.map { text throws(Rule::Rule.Error) in try Rule::Rule.Readme.Interface(json: text) }
        var sources: [Swift.String] = []
        for entry in try Self.entries(of: "Sources") where entry.hasSuffix("Test Support") {
            for file in try Rule.Application.Allocations.swiftFiles(under: "Sources/\(entry)") {
                sources.append(try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file)))
            }
        }
        let laws = Rule::Rule.Readme.Laws(sources: sources)
        let generated = Rule::Rule.Readme.render(repository: repository, row: row, manifest: manifest, interface: interface, laws: laws)
        guard check else {
            print(generated, terminator: "")
            return 0
        }
        let path = try Rule.Application.Compose.path("README.md")
        let existing = File(path).stat.isFile ? try Rule.Application.Rename.text(at: path) : nil
        let findings = Rule::Rule.Readme.findings(existing: existing, generated: generated, interface: interface, laws: laws)
        for finding in findings { print("\(repository)\t\(finding.code)\t\(finding.message)") }
        return findings.isEmpty ? 0 : 1
    }

    private static func entries(of directory: Swift.String) throws(Rule::Rule.Error) -> [Swift.String] {
        guard File(try Rule.Application.Compose.path(directory)).stat.isDirectory else { return [] }
        return try Rule.Application.Sweep.Graph.entries(of: directory).sorted()
    }

    private static func record(of repository: Swift.String, at path: Swift.String) async throws(Rule::Rule.Error) -> Swift.String? {
        guard path.isEmpty else { return try Rule.Application.Rename.text(at: Rule.Application.Compose.path(path)) }
        let location = Rule::Rule.Readme.Interface.location(of: repository)
        return try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) -> Swift.String? in
            let output: Process.Output
            do throws(Process.Error) {
                output = try Process.Spawn.run(
                    .init(
                        executable: "curl",
                        arguments: ["--silent", "--show-error", "--location", "--max-time", "60", "--write-out", "\n%{http_code}", location],
                        stdout: .pipe,
                        stderr: .pipe
                    )
                )
            } catch {
                throw .process("cannot run curl to fetch the interface record: \(error)")
            }
            let text = Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
            guard case .exited(0) = output.status, let newline = text.lastIndex(of: "\n") else {
                throw .process("cannot fetch \(location): curl ended \(output.status)")
            }
            let status = text[text.index(after: newline)...]
            if status == "404" { return nil }
            guard status == "200" else { throw .process("cannot fetch \(location): HTTP \(status)") }
            return Swift.String(text[..<newline])
        }
    }
}
