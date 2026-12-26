#if Command
    package import Command
    import Environment
    import File_System
    import Git
    import Git_Client
    import Guidance
    import JSON
    import Process
    import Process_Current
    package import Rule
    package import Rule_Checkout
    import Rule_Linter_Rule_Manifest
    import Rule_Manifest

    extension Rule.Application {
        package struct Context: Sendable, Command::Command.`Protocol` {
            package var paths: [Swift.String]
            package var targets: [Swift.String]
            package var kinds: [Swift.String]
            package var part: Swift.String

            package init(paths: [Swift.String] = [], targets: [Swift.String] = [], kinds: [Swift.String] = [], part: Swift.String = "") {
                self.paths = paths
                self.targets = targets
                self.kinds = kinds
                self.part = part
            }
        }
    }

    extension Rule.Application.Context {
        package static let location: Swift.String = "https://rule.codes/guidance.json"

        package static let variable: Swift.String = "RULE_GUIDANCE"

        package static let bound: Swift.Int = 28_000

        package static var configuration: Command::Command.Configuration {
            .init(
                name: "context",
                abstract: "Print what to know before the work in the current checkout: the judgement texts that fit it and the lint rules it must obey.",
                discussion: """
                    Run it anywhere in a Git checkout. The repository is the one that origin names; the package is the \
                    nearest Package.swift at or above the current directory, or above the first path given, inside the checkout. \
                    The work is what you state: the paths you will write, from which target and kind of file are read, \
                    --target and --kind, each any number of times. When you state nothing, it is the Swift files that \
                    differ from where the branch left origin/main; when there are none either, it is every kind of file, \
                    and the package's targets are named. The second line of the output says which of the three it was. \
                    The first part is the judgement texts of rule.codes that fit: it asks \(location), or the address \
                    that \(variable) holds, with the repository, the manifest's direct dependencies, the targets and the \
                    kinds, and what the manifest says: the kind of leaf, whether the package has a store, and for each \
                    target its own packages, its reach and the target it tests (printed under the work, and sent when \
                    the address reads them). It prints each part under its id with the facts that made it fit, then the parts that were \
                    not sent and why, and the parts that could not be judged because the public census states no class \
                    for the repository. The second part is the lint rules for those kinds of file, one line each, as \
                    `rule codes lint` judges this package. When both are over \(bound) characters together, \
                    the second is counted and the command that prints it is named. --part texts or --part rules \
                    prints that part alone, whatever its size. When the address does not answer, the output says that no \
                    guidance was received, still prints the lint rules, and the exit status is 1.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option<Self, Swift.String>.Many(
                    \.targets,
                    name: .long(.literal("target")),
                    placeholder: "name",
                    help: .init(abstract: "A target the session will write. Repeat it.")
                )
                Command::Command.Option<Self, Swift.String>.Many(
                    \.kinds,
                    name: .long(.literal("kind")),
                    placeholder: "manifest|source|test",
                    help: .init(abstract: "A kind of file the session will write. Repeat it.")
                )
                Command::Command.Option(
                    \.part,
                    name: .long(.literal("part")),
                    placeholder: "texts|rules",
                    help: .init(abstract: "Print only the judgement texts, or only the lint rules, whatever the size.")
                )
                Command::Command.Positional<Self, Swift.String>.Many(
                    \.paths,
                    name: "paths",
                    placeholder: "path",
                    help: .init(abstract: "A file or folder the session will write; it need not exist yet.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let address = Environment.read(Self.variable).flatMap { $0.isEmpty ? nil : $0 } ?? Self.location
            let answer = try await answer(at: ".", asking: address)
            print(answer.text, terminator: "")
            Process.Exit.normal(answer.code)
        }
    }

    extension Rule.Application.Context {
        func answer(at directory: File.Path, asking address: Swift.String) async throws(Rule::Rule.Error) -> (text: Swift.String, code: Swift.Int32) {
            let part = try Part.stated(part)
            let place = try Place(at: directory, paths: paths)
            let graph = Self.graph(of: place)
            let work = try Work(targets: targets, kinds: kinds, place: place, among: graph?.targets.map(\.name) ?? [])
            let checkout = Self.checkout(of: place, work: work)
            var texts: Swift.Result<Swift.String, Rule::Rule.Error>?
            if part != .rules {
                do throws(Rule::Rule.Error) {
                    let text = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in try Self.asked(address, checkout: checkout) }
                    texts = .success(try Self.markdown(text, repository: checkout.repository))
                } catch {
                    texts = .failure(error)
                }
            }
            var rules: Swift.Result<Listing, Rule::Rule.Error>?
            if part != .texts {
                do throws(Rule::Rule.Error) {
                    rules = .success(try await Self.rules(for: work.kinds, in: place))
                } catch {
                    rules = .failure(error)
                }
            }
            return Self.composed(
                head: ([Self.line(of: place), work.line] + Self.stated(by: checkout)).map { $0 + "\n" }.joined(),
                texts: texts,
                rules: rules,
                bound: part == nil ? Self.bound : .max,
                again: again
            )
        }

        static func graph(of place: Place) -> Manifest.Graph? {
            place.folder == nil ? nil : ManifestPackageSources.graph(root: "\(place.root)")
        }

        static func checkout(of place: Place, work: Work) -> Rule::Rule.Checkout {
            Rule::Rule.Checkout(
                reading: place.top,
                repository: place.repository,
                folder: place.folder.flatMap { $0.isEmpty ? nil : Git.Path(rawValue: $0) },
                targets: work.targets,
                kinds: work.kinds
            )
        }

        static func stated(by checkout: Rule::Rule.Checkout) -> [Swift.String] {
            var lines: [Swift.String] = []
            if let leaf = checkout.leaf {
                lines.append(
                    "The manifest says: leaf \(leaf.rawValue)\(checkout.inferred ? ", read from the folder's name" : ""); "
                        + "the package has \(checkout.store ? "a" : "no") store."
                )
            }
            func list(_ names: [Swift.String]) -> Swift.String { names.isEmpty ? "none" : names.joined(separator: ", ") }
            for target in checkout.facts {
                lines.append(
                    "Target \(target.name): own packages \(list(target.own)); reach \(list(target.reach))"
                        + (target.tested.map { "; tests \($0)" } ?? "") + "."
                )
            }
            return lines
        }

        var again: Swift.String {
            let quoted = Rule.Application.Conformances.quoted
            let words = targets.map { "--target \(quoted($0))" } + kinds.map { "--kind \(quoted($0))" } + paths.map(quoted)
            return (["rule codes context --part rules"] + words).joined(separator: " ")
        }

        static func line(of place: Place) -> Swift.String {
            guard place.folder == nil else { return "Context of \(place.repository), \(Place.named(place.folder))." }
            let packages = place.packages
            return "Context of \(place.repository), with no package: no Package.swift stands at or above this place in the checkout, so no dependencies are stated. "
                + (packages.isEmpty ? "No folder of the checkout holds one." : "Folders that hold one: \(packages.joined(separator: ", ")).")
        }

        static func composed(
            head: Swift.String,
            texts: Swift.Result<Swift.String, Rule::Rule.Error>?,
            rules: Swift.Result<Listing, Rule::Rule.Error>?,
            bound: Swift.Int,
            again: Swift.String
        ) -> (text: Swift.String, code: Swift.Int32) {
            var text = head
            var code: Swift.Int32 = 0
            switch texts {
            case nil: break
            case .success(let markdown): text += "\n# Judgement texts\n\n\(markdown)"

            case .failure(let error):
                text += "\n# Judgement texts\n\n\(error)\n"
                code = 1
            }
            switch rules {
            case nil: break

            case .success(let listing):
                let section = "\n# Lint rules\n\n\(listing.text)" + (listing.text.hasSuffix("\n") ? "" : "\n")
                if listing.rules == 0 || text.count + section.count <= bound {
                    text += section
                } else {
                    text +=
                        "\n# Lint rules\n\nNot printed: \(listing.rules) rules in \(section.count) characters, which with the above is more than "
                        + "the \(bound) characters one answer holds. This prints them:\n\n    \(again)\n"
                }

            case .failure(let error):
                text += "\n# Lint rules\n\nThe lint rules could not be listed: \(error)\n"
                code = 1
            }
            return (text, code)
        }

        private static func rules(for kinds: [Rule::Rule.Source.Kind], in place: Place) async throws(Rule::Rule.Error) -> Listing {
            guard place.folder != nil else {
                return Listing(
                    text: "Lint judges a package, and there is none here. "
                        + (place.packages.isEmpty
                            ? "The checkout holds none."
                            : "Run this command in one of these folders, or give it a path in one: \(place.packages.joined(separator: ", ")).")
                )
            }
            let git = Git.Client()
            let revision: Swift.String
            do throws(Git.Client.Error) {
                revision = try git.head(at: place.top).description
            } catch {
                throw .repository("cannot read the Git checkout at \(place.top): \(error)")
            }
            var notes: [Swift.String] = []
            var inventory: Rule::Rule.Inventory?
            var roles = Rule::Rule.Roles()
            do throws(Rule::Rule.Error) {
                inventory = try await Rule::Rule.Inventory.obtain("")
                roles = try await Rule::Rule.Roles.obtain("")
            } catch {
                notes.append("Not all of rule.codes' facts about \(place.repository) were read, so rules of its class may be missing: \(error)")
            }
            let setting = try Rule.Application.Lint.Setting(
                at: place.root,
                origin: place.repository,
                revision: revision,
                inventory: inventory ?? .init(rows: []),
                roles: roles,
                git: git
            )
            if inventory != nil { notes += setting.notes }
            return Listing(listed: try await setting.rules(for: kinds, brief: true), notes: notes)
        }
    }

    extension Rule.Application.Context {
        package static func asked(_ address: Swift.String, checkout: Rule::Rule.Checkout) throws(Rule::Rule.Error) -> Swift.String {
            var output = try Self.fetched(address, query: checkout.query)
            if case .exited(22) = output.status, checkout != checkout.bare {
                output = try Self.fetched(address, query: checkout.bare.query)
            }
            guard case .exited(0) = output.status else {
                let said =
                    Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self)
                    .trimmingPrefix("curl: ").split(separator: "\n").first.map(Swift.String.init) ?? "\(output.status)"
                throw .process("no guidance was received: \(address) did not answer: \(said)")
            }
            return Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
        }

        private static func fetched(_ address: Swift.String, query: Swift.String) throws(Rule::Rule.Error) -> Process.Output {
            let location = address + (address.contains("?") ? "&" : "?") + query
            let output: Process.Output
            do throws(Process.Error) {
                output = try Process.Spawn.run(
                    .init(
                        executable: "curl",
                        arguments: ["--silent", "--show-error", "--fail", "--location", "--max-time", "60", location],
                        stdout: .pipe,
                        stderr: .pipe
                    )
                )
            } catch {
                throw .process("no guidance was received: cannot run curl to ask \(address): \(error)")
            }
            return output
        }

        package static func markdown(_ text: Swift.String, repository: Rule::Rule.Repository.Slug) throws(Rule::Rule.Error) -> Swift.String {
            let document: JSON
            let answer: Guidance.Answer
            do throws(JSON.Error) {
                document = try JSON.parse(text)
                answer = try Guidance.Answer(json: document)
            } catch {
                throw .configuration("no guidance was received: the answer is not the JSON form of an answer: \(error)")
            }
            let release = Swift.String(document["release"] as JSON?) ?? "unnamed"
            var facts: [Swift.String] = []
            for part in answer.parts {
                for fact in part.facts where !facts.contains(fact) { facts.append(fact) }
            }
            var lines: [Swift.String] = [
                "Guidance of release \(release) for \(repository).",
                facts.isEmpty ? "Facts that fit: none." : "Facts that fit: \(facts.joined(separator: ", ")).",
            ]
            for part in answer.parts {
                lines += [
                    "",
                    "## \(part.id)",
                    "",
                    part.facts.isEmpty
                        ? "Fits: always."
                        : "Fits because: \(part.facts.joined(separator: ", ")).",
                    "",
                    part.text.hasSuffix("\n") ? Swift.String(part.text.dropLast()) : part.text,
                ]
            }
            lines += ["", "## Not sent", ""]
            lines.append(
                answer.past == .zero
                    ? "None: every part that fits was sent."
                    : "\(answer.past) parts that fit: past the bound of bytes of one answer."
            )
            let unjudged = document["unknown"].array?.compactMap(Self.unjudged) ?? []
            if !unjudged.isEmpty {
                lines += [
                    "",
                    "## Not judged",
                    "",
                    "The public census states no class for \(repository), so these parts may fit and were not sent: "
                        + "\(unjudged.joined(separator: ", ")). Ask the signed-in rule.codes tool guidance with the same facts.",
                ]
            }
            return lines.joined(separator: "\n") + "\n"
        }

        private static func unjudged(_ part: JSON) -> Swift.String? {
            if let id = Swift.String(part as JSON?) { return id }
            guard let id = Swift.String(part["id"] as JSON?) else { return nil }
            let classes = part["classes"].array?.compactMap { Swift.String($0 as JSON?) } ?? []
            return classes.isEmpty ? id : "\(id) (fits a repository of class \(classes.joined(separator: " or ")))"
        }
    }
#endif
