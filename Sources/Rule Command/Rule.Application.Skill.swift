#if Command
    package import Command
    import Environment
    import File_System
    import Git
    import Git_Client
    import Guidance
    import JSON
    import Process
    package import Rule
    package import Rule_Checkout
    import Rule_Linter_Rule_Manifest

    extension Rule.Application {
        package struct Skill: Sendable, Command::Command.`Protocol` {
            package var targets: [Swift.String]
            package var kinds: [Swift.String]

            package init(targets: [Swift.String] = [], kinds: [Swift.String] = []) {
                self.targets = targets
                self.kinds = kinds
            }
        }
    }

    extension Rule.Application.Skill {
        package static let location: Swift.String = "https://rule.codes/guidance.json"

        package static let variable: Swift.String = "RULE_GUIDANCE"

        package static var configuration: Command::Command.Configuration {
            .init(
                name: "skill",
                abstract: "Print the parts of the judgement texts that fit the work in the current checkout.",
                discussion: """
                    Run it in a package directory of a Git checkout. It states the checkout as facts: the \
                    repository that origin names, the manifest's direct dependencies, and the targets (--target) \
                    and kinds of file (--kind: manifest, source or test) the session will write, each any number \
                    of times. It asks \(location) with those facts, or the address that \(variable) holds, and \
                    prints the answer as markdown: the release and the repository, the facts that fit, each part \
                    under its id with the facts that made it fit, then the parts that were not sent and why, and the parts that could not be judged because \
                    the public census states no class for the repository. \
                    When the address does not answer, it fails and says that no guidance was received.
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
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let root: File.Path
            do throws(File.System.Canonical.Error) {
                root = try File.System.Canonical.resolve(".")
            } catch {
                throw .filesystem("cannot resolve the current directory: \(error)")
            }
            let remote: Swift.String
            do throws(Git.Client.Error) {
                remote = try Git.Client().remote("origin", at: root)
            } catch {
                throw .repository("cannot read the Git checkout at \(root): \(error)")
            }
            let checkout = try Self.checkout(root: "\(root)", remote: remote, targets: targets, kinds: kinds)
            let address = Environment.read(Self.variable).flatMap { $0.isEmpty ? nil : $0 } ?? Self.location
            let text = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                try Self.asked(address, checkout: checkout)
            }
            print(try Self.markdown(text, repository: checkout.repository), terminator: "")
        }
    }

    extension Rule.Application.Skill {
        package static func checkout(
            root: Swift.String,
            remote: Swift.String,
            targets: [Swift.String],
            kinds: [Swift.String]
        ) throws(Rule::Rule.Error) -> Rule::Rule.Checkout {
            let repository = try Rule::Rule.Repository.origin(remote)
            guard let graph = ManifestPackageSources.graph(root: root) else {
                throw .configuration("run it in a package directory; \(root) has no Package.swift")
            }
            var stated: [Rule::Rule.Source.Kind] = []
            for kind in kinds {
                guard let known = Rule::Rule.Source.Kind(rawValue: kind) else {
                    let names = Rule::Rule.Source.Kind.allCases.map(\.rawValue).joined(separator: ", ")
                    throw .configuration("--kind \(kind) is no kind of file; it is one of \(names)")
                }
                stated.append(known)
            }
            return Rule::Rule.Checkout(
                repository: repository,
                dependencies: graph.dependencies.map(\.identity),
                targets: targets,
                kinds: stated
            )
        }

        package static func asked(_ address: Swift.String, checkout: Rule::Rule.Checkout) throws(Rule::Rule.Error) -> Swift.String {
            let location = address + (address.contains("?") ? "&" : "?") + checkout.query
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
            guard case .exited(0) = output.status else {
                let said =
                    Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self)
                    .trimmingPrefix("curl: ").split(separator: "\n").first.map(Swift.String.init) ?? "\(output.status)"
                throw .process("no guidance was received: \(address) did not answer: \(said)")
            }
            return Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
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
            let unjudged = document["unknown"].array?.compactMap { Swift.String($0 as JSON?) } ?? []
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
    }
#endif
