#if Command
    package import Command
    import Compiler
    import Compiler_Symbol_Graph
    import Console
    import File_System
    import Git
    import JSON
    import Path
    import Process
    import Process_Current
    import Product_Macro
    package import Rule
    import Rule_CI_Validation
    import Rule_Counted
    import Rule_Laws
    import Rule_Readme

    extension Rule.Application {
        @Memberwise
        package struct Readme: Sendable, Command::Command.`Protocol` {
            package var repository: Swift.String = ""
            package var inventory: Swift.String = ""
            package var interface: Swift.String = ""
            package var offer: Swift.String = ""
            package var catalogue: Swift.String = ""
            package var local: Swift.Bool = false
            package var check: Swift.Bool = false
            package var write: Swift.Bool = false
            package var json: Swift.Bool = false
        }
    }

    extension Rule.Application.Readme {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "readme",
                abstract: "Print or write the package's generated README, or check README.md against it.",
                discussion: """
                    Run it in a package directory. The README holds the repository's description and class from \
                    rule.codes' inventory, the licence, the install lines of its library products, \
                    the products, traits and platforms of Package.swift, the types and \
                    protocols of the public interface rule.codes records for the repository, the operations of each \
                    @Interface its targets declare (by name, and by HTTP method and path where the operation has a \
                    route), and the law functions \
                    of its Test Support targets, in the directories Package.swift gives them: their package functions \
                    whose result names Violation, and the package static functions returning Bool in a type named \
                    Laws. The Laws section lists the law functions only, and a package with none has no Laws \
                    section. --write writes the generated README to README.md, \
                    which it reads first; a shell redirect to README.md empties the file before it can be read, \
                    so its `## Left out` and `## Notice` sections would be lost. A README.md that holds other text the \
                    generator does not write (a section, a paragraph or a remark on an item) is left as it is: --write \
                    stops and names that text, and --check names it as README-HANDWRITTEN beside README-GENERATED. A \
                    repository of rule-forks keeps a README of its own, by the judgement text rule-codes-forks: --check \
                    has nothing to judge there (state empty), and the generator writes none. Those two sections of README.md \
                    stay word for word at the end of the generated README, `## Left out` first: it lists what the \
                    package leaves out of what it implements, with the reason, and `## Notice` holds the licence \
                    notices of third-party code. Where README.md has one of them no more, the section of the newest \
                    commit of README.md that held it comes back; a package that never had one gets none. A repository \
                    with no interface record gets no Interface section. --local makes both \
                    from the checkout instead, for a repository rule.codes does not hold, such as a private one: the \
                    inventory statement from .github/metadata.yaml (its description and class lines) and the platforms \
                    of Package.swift, and the interface record from the symbol graphs `swift package \
                    dump-symbol-graph` writes for the library targets, as the sweep's interface check records them; \
                    it fetches nothing and sends nothing. The licence line stands above the install lines, in the \
                    README of every repository that is not private: AGPL 3.0 only, or the commercial licence with its \
                    lowest yearly price and the link to https://rule.codes/licence. The price is the lowest yearly \
                    figure of the published offer, https://rule.codes/licence.json, or of the local copy --offer \
                    names; with --local and no --offer the line names no price. A repository whose inventory statement \
                    names a vendor (vendor) is a vendor interface: its README starts by saying that it is unofficial \
                    and not affiliated with the vendor. Where the statement names well-known Swift packages that share a \
                    module or a package name with this one (clash), the README says under the install lines what a user \
                    who wants both writes, and it says so too for a module clash of any package beneath this one, by \
                    census's catalogue (--catalogue names a local copy; with --inventory and without it, and with \
                    --local, nothing beneath is read). The field holds `owner/repo Module Alias [Product]` entries separated by \
                    `;`: `-` for Module where only the package name is shared, and for Alias the new name of their \
                    module, `ours:Name` for the new name of ours, or `-` where no alias is known to work. Where the statement answers the later documents that replaced or \
                    changed the one the package implements (later), the section `## Later documents` has one line for \
                    each: `- Follows RFC 9557: ` or `- Does not follow RFC 9846: `, then the reason. The answer is \
                    stated with the signed-in tool census_state, never written in README.md. --check prints \
                    README-GENERATED when README.md is not the generated text, README-INTERFACE-STALE in its place when \
                    Sources or Package.swift changed since the commit of rule.codes' interface record (without --check \
                    the command then stops and writes nothing), and README-LEFT-OUT or \
                    README-NOTICE when README.md has no `## Left out` or `## Notice` section but an earlier commit \
                    of it had one. --check --json prints instead one JSON \
                    object, as coverage and conformances print theirs: package, state (green or red), the count of \
                    each finding under its code, and the counts of law functions and law bullets. The exit status is 0 when it printed the README or \
                    found nothing, 1 when it found something, and 2 when it could not run.

                    The family of a README says which checks `rule codes ci -- package validate` holds it to. It is stated \
                    per repository in rule.codes' inventory, as the field readme of the signed-in tool census_state; a \
                    repository with none stated gets the finding README-family-unset. The families:

                    """ + Rule.CI.Validation.Readme.Family.help
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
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
                    help: .init(abstract: "A local copy of the interface record, as rule.codes serves it or census interface writes it (default: fetched from rule.codes).")
                )
                Command::Command.Option(
                    \.catalogue,
                    name: .long(.literal("catalogue")),
                    placeholder: "path",
                    help: .init(abstract: "A local copy of census's catalogue of packages (default: fetched from rule.codes).")
                )
                Command::Command.Option(
                    \.offer,
                    name: .long(.literal("offer")),
                    placeholder: "path",
                    help: .init(abstract: "A local copy of the published offer (default: fetched from rule.codes).")
                )
                Command::Command.Flag(
                    \.local,
                    name: .long(.literal("local")),
                    help: .init(
                        abstract: "Make the inventory statement from .github/metadata.yaml and the interface record from a local build."
                    )
                )
                Command::Command.Flag(
                    \.check,
                    name: .long(.literal("check")),
                    help: .init(abstract: "Check README.md against the generated README.")
                )
                Command::Command.Flag(
                    \.write,
                    name: .long(.literal("write")),
                    help: .init(abstract: "Write the generated README to README.md, keeping its Left out and Notice sections.")
                )
                Command::Command.Flag(
                    \.json,
                    name: .long(.literal("json")),
                    help: .init(abstract: "With --check, print one JSON object with the counted findings.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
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
            guard let slug = Rule.Repository.Slug(repository) else { throw .configuration("give --repository owner/name") }
            if write, check { throw .configuration("give --write or --check, not both") }
            if local, !inventory.isEmpty || !self.interface.isEmpty { throw .configuration("give --local or --inventory and --interface, not both") }
            if slug.owner.description == Rule.forks { return try fork(slug) }
            let package = try Rule.Application.Rename.text(at: Rule.Application.Compose.path("Package.swift"))
            let manifest = Rule::Rule.Readme.Manifest(package)
            let row: Rule::Rule.Inventory.Row?
            let interface: Rule::Rule.Readme.Interface?
            var carried: [Rule::Rule.Readme.Clash] = []
            let published: Swift.String? =
                if !offer.isEmpty {
                    try Rule.Application.Rename.text(at: Rule.Application.Compose.path(offer))
                } else if local {
                    nil
                } else {
                    try await Self.fetched(Rule::Rule.Readme.Offer.location, what: "the published offer")
                }
            if !local, published == nil { throw .process("\(Rule::Rule.Readme.Offer.location) answers 404") }
            let terms = try published.map { text throws(Rule::Rule.Error) in try Rule::Rule.Readme.Offer(json: text) }
            if local {
                row = try Self.metadata().row(repository: slug, manifest: manifest)
                interface = try await Self.built(Rule::Rule.Counted.Manifest(package))
            } else {
                let rows = try await Rule.Inventory.obtain(inventory)
                row = rows[repository]
                if inventory.isEmpty || !catalogue.isEmpty {
                    let takes = try Self.takes(
                        try await Rule.Inventory.text(catalogue, from: Rule.Inventory.catalogue, as: "census's catalogue", option: "--catalogue")
                    )
                    carried = try Rule::Rule.Readme.Clash.carried(by: slug, takes: takes) { rows[$0]?.clash }
                }
                let record = try await Self.record(of: slug, at: self.interface)
                interface = try record.map { text throws(Rule::Rule.Error) in try Rule::Rule.Readme.Interface(json: text) }
            }
            let stale = local ? false : try Self.stale(interface)
            if stale, !check {
                throw .configuration(
                    "the interface record is of \(interface?.sha?.description ?? ""), and Sources or Package.swift changed since; wait for the next sweep"
                )
            }
            let laws = Rule::Rule.Laws(supports: try Rule.Application.Laws.sources(under: manifest.supports))
            var declarations: [Swift.String] = []
            for directory in manifest.sources {
                for file in try Rule.Application.Allocations.swiftFiles(under: directory) {
                    declarations.append(try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file)))
                }
            }
            let path = try Rule.Application.Compose.path("README.md")
            let existing = File(path).stat.isFile ? try Rule.Application.Rename.text(at: path) : nil
            let recovered = Rule::Rule.Readme.Kept.allCases.filter { $0.section(in: existing) == nil }.compactMap(Self.earlier)
            let earlier = recovered.isEmpty ? nil : recovered.joined(separator: "\n\n")
            let generated = Rule::Rule.Readme.render(
                repository: slug,
                row: row,
                manifest: manifest,
                interface: interface,
                contracts: Rule::Rule.Readme.contracts(in: declarations),
                offer: terms,
                laws: laws,
                clashes: try Rule::Rule.Readme.Clash.stated(row?.clash, of: slug),
                carried: carried,
                existing: existing,
                earlier: earlier
            )
            if write {
                let handwritten = Rule::Rule.Readme.handwritten(in: existing)
                guard existing == generated || handwritten.isEmpty else {
                    throw .configuration(Rule::Rule.Readme.Finding.handwritten(handwritten).message)
                }
                if existing != generated { try Rule.Application.Rename.write(generated, to: path) }
                return 0
            }
            guard check else {
                print(generated, terminator: "")
                return 0
            }
            let findings = Rule::Rule.Readme.findings(existing: existing, generated: generated, earlier: earlier, stale: stale)
            if json {
                func count(_ code: Swift.String) -> JSON { .number(findings.count { $0.code == code }) }
                let handwritten = findings.compactMap { finding in
                    if case .handwritten(let lines) = finding { Rule::Rule.Readme.Finding.shown(lines) } else { nil }
                }
                print(
                    JSON.object([
                        ("package", .string(repository)),
                        ("state", .string(findings.isEmpty ? "green" : "red")),
                        ("README-GENERATED", count("README-GENERATED")),
                        ("README-INTERFACE-STALE", count("README-INTERFACE-STALE")),
                        ("README-NOTICE", count("README-NOTICE")),
                        ("README-LEFT-OUT", count("README-LEFT-OUT")),
                        ("README-HANDWRITTEN", count("README-HANDWRITTEN")),
                        ("handwritten", handwritten.first.map(JSON.string) ?? .null),
                        ("law functions", .number(laws.names.count)),
                        ("law bullets", .number(Rule::Rule.Readme.bullets(in: existing ?? "").count)),
                    ]).serialize()
                )
            } else {
                for finding in findings { print("\(repository)\t\(finding.code)\t\(finding.message)") }
            }
            return findings.isEmpty ? 0 : 1
        }

        private func fork(_ slug: Rule::Rule.Repository.Slug) throws(Rule::Rule.Error) -> Swift.Int32 {
            guard check else { throw .configuration(Rule::Rule.Readme.fork) }
            print(json ? Rule::Rule.Readme.fork(slug).serialize() : "\(repository)\t\(Rule::Rule.Readme.fork)")
            return 0
        }

        static func takes(_ text: Swift.String) throws(Rule::Rule.Error) -> [Swift.String: [Swift.String]] {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(text)
            } catch {
                throw .configuration("census's catalogue is not JSON: \(error)")
            }
            guard let entries = document["entries"].array else { throw .configuration("census's catalogue holds no entries array") }
            var takes: [Swift.String: [Swift.String]] = [:]
            for entry in entries {
                guard let repository = Swift.String(entry["repository"] as JSON?) else { continue }
                takes[repository] = (entry["takes"].array ?? []).compactMap { Swift.String($0 as JSON?) }
            }
            return takes
        }

        private static func earlier(_ kept: Rule::Rule.Readme.Kept) -> Swift.String? {
            guard let log = git(["log", "--format=%H", "-S", kept.rawValue, "--", "README.md"]) else { return nil }
            guard let commit = log.split(separator: "\n").first else { return nil }
            for revision in ["\(commit)", "\(commit)^"] {
                let text = git(["show", "\(revision):README.md"])
                if let section = kept.section(in: text) { return section }
            }
            return nil
        }

        static func stale(_ interface: Rule::Rule.Readme.Interface?, in folder: Swift.String = ".") throws(Rule::Rule.Error) -> Swift.Bool {
            guard let sha = interface?.sha?.description else { return false }
            let commit = "\(sha)^{commit}"
            if git(["-C", folder, "cat-file", "-e", commit]) == nil {
                _ = git(["-C", folder, "fetch", "--quiet", "origin", sha])
                guard git(["-C", folder, "cat-file", "-e", commit]) != nil else {
                    throw .process("the interface record is of \(sha), a commit this checkout and its origin do not have")
                }
            }
            guard let changed = git(["-C", folder, "diff", "--name-only", sha, "HEAD", "--", "Sources", "Package.swift"]) else {
                throw .process("git cannot compare \(sha) with HEAD")
            }
            return !changed.isEmpty
        }

        private static func git(_ arguments: [Swift.String]) -> Swift.String? {
            do throws(Process.Error) {
                let output = try Process.Spawn.run(
                    .init(executable: "/usr/bin/env", arguments: ["git"] + arguments, stdout: .pipe, stderr: .pipe)
                )
                guard case .exited(0) = output.status else { return nil }
                return Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
            } catch {
                return nil
            }
        }

        private static func metadata() throws(Rule::Rule.Error) -> Rule::Rule.Readme.Metadata {
            let path = try Rule.Application.Compose.path(Rule::Rule.Readme.Metadata.path.description)
            guard File(path).stat.isFile else {
                throw .configuration("--local reads \(Rule::Rule.Readme.Metadata.path), and the checkout has none")
            }
            return Rule::Rule.Readme.Metadata(yaml: try Rule.Application.Rename.text(at: path))
        }

        private static func built(_ manifest: Rule::Rule.Counted.Manifest) async throws(Rule::Rule.Error) -> Rule::Rule.Readme.Interface {
            let root: Swift.String
            do throws(File.System.Canonical.Error) {
                root = "\(try File.System.Canonical.resolve("."))"
            } catch {
                throw .filesystem("cannot resolve the current directory: \(error)")
            }
            let graphs = try await Rule.Application.Unused.graphs(build: ".build")
            var modules: [Swift.String: [Rule::Rule.Readme.Interface.Symbol]] = [:]
            var seen: Swift.Set<Swift.String> = []
            for library in manifest.libraries {
                for graph in graphs {
                    for symbol in graph.declared(in: "\(root)/\(library.path)") where seen.insert(symbol.identifier).inserted {
                        modules[graph.module, default: []].append(.init(kind: symbol.kind, name: symbol.name))
                    }
                }
            }
            return Rule::Rule.Readme.Interface(
                sha: nil,
                modules: modules.keys.sorted().map { .init(name: $0, symbols: modules[$0] ?? []) }
            )
        }

        private static func record(of repository: Rule::Rule.Repository.Slug, at path: Swift.String) async throws(Rule::Rule.Error) -> Swift.String? {
            guard path.isEmpty else { return try Rule.Application.Rename.text(at: Rule.Application.Compose.path(path)) }
            return try await fetched(Rule::Rule.Readme.Interface.location(of: repository), what: "the interface record")
        }

        private static func fetched(_ location: Swift.String, what: Swift.String) async throws(Rule::Rule.Error) -> Swift.String? {
            try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) -> Swift.String? in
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
                    throw .process("cannot run curl to fetch \(what): \(error)")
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
#endif
