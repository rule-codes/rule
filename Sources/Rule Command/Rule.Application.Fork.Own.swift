#if Command
    package import Command
    import File_System
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition
    import Rule_Fork
    import Rule_Source

    extension Rule.Application.Fork {
        // UNFROZEN: the command will gain options.
        package struct Own: Sendable, Command::Command.`Protocol` {
            package var directories: [Swift.String]
            package var work: Swift.String
            package var inventory: Swift.String
            package var json: Swift.Bool

            package init(
                directories: [Swift.String] = [],
                work: Swift.String = "",
                inventory: Swift.String = "",
                json: Swift.Bool = false
            ) {
                self.directories = directories
                self.work = work
                self.inventory = inventory
                self.json = json
            }
        }
    }

    extension Rule.Application.Fork.Own {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "own",
                abstract: "Count the fork's own code beside its upstream's.",
                discussion: """
                    Each directory is the checkout of a fork (default: the current directory). A fork's row in \
                    rule.codes' inventory, found by origin's address, names its upstream and the version it matches; \
                    the command clones the upstream at that version's tag into the work directory. Each Swift file \
                    under `Sources` of both is parsed. A declaration is of the package's own unless it is a \
                    typealias, an import (a re-export included) or a one-call forwarder: a function, an initializer, \
                    a subscript or a property whose body is one call or one reference, with `return`, `try` and \
                    `await` around it, or a stored property whose value is one; a setter that assigns one reference \
                    to another forwards too. An extension counts only its members; a type counts its header and its \
                    closing brace, and its members are measured apart; a protocol and any other declaration count \
                    whole. A declaration's lines run from its first token to its last, its comments left out. The \
                    command prints each declaration of the fork's own with its lines, then a line with their count \
                    and lines beside the same two numbers for the upstream. With --json it prints one JSON object \
                    per fork instead. The exit status is 0, or 2 when a fork could not be measured.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.work,
                    name: .long(.literal("work")),
                    placeholder: "directory",
                    help: .init(abstract: "Where each fork gets a directory for its upstream's clone (default: under TMPDIR).")
                )
                Command::Command.Option(
                    \.inventory,
                    name: .long(.literal("inventory")),
                    placeholder: "path",
                    help: .init(abstract: Rule.Inventory.help)
                )
                Command::Command.Flag(
                    \.json,
                    name: .long(.literal("json")),
                    help: .init(abstract: "Print one JSON object per fork.")
                )
                Command::Command.Positional<Self, Swift.String>.Many(
                    \.directories,
                    name: "directories",
                    placeholder: "directory",
                    arity: .atLeast(0),
                    help: .init(abstract: "A fork's checkout (default: the current directory).")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            var unmeasured = false
            for directory in directories.isEmpty ? ["."] : directories {
                do throws(Rule::Rule.Error) {
                    print(try await measure(directory))
                } catch {
                    print(Rule::Rule.Fork.Own.line(unmeasured: directory, reason: "\(error)"))
                    unmeasured = true
                }
            }
            Process.Exit.normal(unmeasured ? 2 : 0)
        }
    }

    extension Rule.Application.Fork.Own {
        private func measure(_ directory: Swift.String) async throws(Rule::Rule.Error) -> Swift.String {
            let (subject, checkout) = try await Rule.Application.Fork.subject(of: directory, inventory: inventory)
            let work = try Rule.Application.Fork.work(self.work, tool: "own", for: subject.repository.description)
            let clone = "\(work)/upstream"
            let json = self.json
            return try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                Rule.Application.Sweep.remove(clone)
                try Rule.Application.Fork.clone(subject.upstream, at: subject.matches, to: clone)
                defer { Rule.Application.Sweep.remove(clone) }
                let fork = Rule::Rule.Fork.Own(files: try Self.sources(of: checkout))
                let upstream = Rule::Rule.Fork.Own(files: try Self.sources(of: clone))
                return json
                    ? Rule::Rule.Fork.Own.json(fork: fork, upstream: upstream, of: subject).serialize()
                    : Rule::Rule.Fork.Own.report(fork: fork, upstream: upstream, of: subject)
            }
        }

        static func sources(
            of checkout: Swift.String,
            under directory: Swift.String? = nil
        ) throws(Rule::Rule.Error) -> [(path: Swift.String, text: Swift.String)] {
            var found: [Swift.String] = []
            for folder in directory.map({ [$0] }) ?? Rule::Rule.Source.Surface.folders {
                found += try paths(of: checkout, under: folder)
            }
            var files: [(path: Swift.String, text: Swift.String)] = []
            for path in found {
                let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(checkout)/\(path)"))
                files.append((path: path, text: text))
            }
            return files
        }

        static func paths(
            of checkout: Swift.String,
            under directory: Swift.String
        ) throws(Rule::Rule.Error) -> [Swift.String] {
            let root = try Rule.Application.Compose.path(directory.isEmpty ? checkout : "\(checkout)/\(directory)")
            guard File(root).stat.isDirectory else { return [] }
            var paths: [Swift.String] = []
            do throws(File.Directory.Walk.Error) {
                try File.Directory(root).walk.files { file in
                    let path = "\(file.path)"
                    if path.hasSuffix(".swift") { paths.append(path) }
                    return .continue
                }
            } catch {
                throw .filesystem("cannot list \(root): \(error)")
            }
            let prefix = "\(root)/"
            return paths.sorted().map { path in
                path.hasPrefix(prefix) ? (directory.isEmpty ? "" : directory + "/") + path.dropFirst(prefix.count) : path
            }
        }
    }
#endif
