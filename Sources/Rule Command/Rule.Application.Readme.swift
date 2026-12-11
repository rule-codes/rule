public import Command
import Console
import File_System
import JSON
import Process
public import Rule
import Rule_Readme

extension Rule.Application {
    public struct Readme: Sendable, Command::Command.`Protocol` {
        public var repository: Swift.String
        public var inventory: Swift.String
        public var interface: Swift.String
        public var check: Swift.Bool
        public var write: Swift.Bool
        public var json: Swift.Bool

        public init(
            repository: Swift.String = "",
            inventory: Swift.String = "",
            interface: Swift.String = "",
            check: Swift.Bool = false,
            write: Swift.Bool = false,
            json: Swift.Bool = false
        ) {
            self.repository = repository
            self.inventory = inventory
            self.interface = interface
            self.check = check
            self.write = write
            self.json = json
        }
    }
}

extension Rule.Application.Readme {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "readme",
            abstract: "Print or write the package's generated README, or check README.md against it.",
            discussion: """
                Run it in a package directory. The README holds the repository's description and class from \
                rule.codes' inventory, the products, traits and platforms of Package.swift, the types and \
                protocols of the public interface rule.codes records for the repository, the operations of each \
                @Interface its targets declare (by name, and by HTTP method and path where the operation has a \
                route), and the law functions \
                of its Test Support targets, in the directories Package.swift gives them: their public functions \
                whose result names Violation, and the public static functions returning Bool in a type named \
                Laws. A Bool law states its name and argument labels as words. A bullet of README.md's Laws \
                section that no law function states stays in the generated Laws section, after the law \
                functions, until a law function states it. --write writes the generated README to README.md, \
                which it reads first; a shell redirect to README.md empties the file before it can be read, \
                so its unstated bullets would be lost. A repository \
                with no interface record gets no Interface section, and no protocol is judged. --check prints \
                README-GENERATED when README.md is not the generated text, README-PROTOCOL-LAW for a public \
                protocol no law function takes a conformer of, and README-LAW-BULLET for a bullet of README.md's \
                Laws section that no law function states. --check --json prints instead one JSON object, as \
                coverage and conformances print theirs: package, state (green, red, or not measured when nothing \
                was found but the repository has no interface record), the count of each finding under its code, \
                with README-PROTOCOL-LAW "not measured" when there is no record, and the counts of protocols (or \
                "not measured"), law functions and law bullets. The exit status is 0 when it printed the README or \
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
            Command::Command.Flag(
                \.write,
                name: .long(.literal("write")),
                help: .init(abstract: "Write the generated README to README.md, keeping its unstated law bullets.")
            )
            Command::Command.Flag(
                \.json,
                name: .long(.literal("json")),
                help: .init(abstract: "With --check, print one JSON object with the counted findings.")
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
        if write, check { throw .configuration("give --write or --check, not both") }
        let row = try await Rule.Inventory.obtain(inventory)[repository]
        let manifest = Rule::Rule.Readme.Manifest(try Rule.Application.Rename.text(at: Rule.Application.Compose.path("Package.swift")))
        let record = try await Self.record(of: repository, at: interface)
        let interface = try record.map { text throws(Rule::Rule.Error) in try Rule::Rule.Readme.Interface(json: text) }
        var sources: [Swift.String] = []
        for directory in manifest.supports {
            for file in try Rule.Application.Allocations.swiftFiles(under: directory) {
                sources.append(try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file)))
            }
        }
        let laws = Rule::Rule.Readme.Laws(sources: sources)
        var declarations: [Swift.String] = []
        for directory in manifest.sources {
            for file in try Rule.Application.Allocations.swiftFiles(under: directory) {
                declarations.append(try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file)))
            }
        }
        let path = try Rule.Application.Compose.path("README.md")
        let existing = File(path).stat.isFile ? try Rule.Application.Rename.text(at: path) : nil
        let generated = Rule::Rule.Readme.render(
            repository: repository,
            row: row,
            manifest: manifest,
            interface: interface,
            contracts: Rule::Rule.Readme.contracts(in: declarations),
            laws: laws,
            existing: existing
        )
        if write {
            if existing != generated { try Rule.Application.Rename.write(generated, to: path) }
            return 0
        }
        guard check else {
            print(generated, terminator: "")
            return 0
        }
        let findings = Rule::Rule.Readme.findings(existing: existing, generated: generated, interface: interface, laws: laws)
        if json {
            func count(_ code: Swift.String) -> JSON { .number(findings.count { $0.code == code }) }
            let measured = interface != nil
            print(
                JSON.object([
                    ("package", .string(repository)),
                    ("state", .string(Rule::Rule.Readme.state(of: findings, measured: measured))),
                    ("README-GENERATED", count("README-GENERATED")),
                    ("README-PROTOCOL-LAW", measured ? count("README-PROTOCOL-LAW") : .string("not measured")),
                    ("README-LAW-BULLET", count("README-LAW-BULLET")),
                    ("protocols", interface.map { .number($0.protocols.count) } ?? .string("not measured")),
                    ("law functions", .number(laws.functions.count)),
                    ("law bullets", .number(Rule::Rule.Readme.bullets(in: existing ?? "").count)),
                ]).serialize()
            )
        } else {
            for finding in findings { print("\(repository)\t\(finding.code)\t\(finding.message)") }
        }
        return findings.isEmpty ? 0 : 1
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
