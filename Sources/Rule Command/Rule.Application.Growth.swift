#if Command
    package import Cardinal
    package import Command
    import Console
    package import File_System
    package import Git
    package import Git_Client
    package import JSON
    import Process
    import Process_Current
    package import Rule
    import Time

    extension Rule.Application {
        package struct Growth: Sendable, Command::Command.`Protocol` {
            package var repository: Swift.String
            package var json: Swift.Bool

            package init(repository: Swift.String = "", json: Swift.Bool = false) {
                self.repository = repository
                self.json = json
            }
        }
    }

    extension Rule.Application.Growth {
        package static let commits: Cardinal = 500

        package static var configuration: Command::Command.Configuration {
            .init(
                name: "growth",
                abstract: "Count the source lines of each target, and say which commits made one grow and which issues they name.",
                discussion: """
                    Run it in a checkout with its history. It counts what the target growth of rule codes lint counts: \
                    the non-blank lines of Swift in each folder of Sources, without tests and test support. Then it reads \
                    the newest \(commits) commits: the parents of each, the targets it grows and the issues its message \
                    names as owner/name#number. In a repository that lint judges, each issue is open, closed or unread, \
                    and one that closed after its commit was open. --json prints one JSON object per target, one per \
                    commit, and last the package, with whether lint judges it and the lines a target may grow. census \
                    report --kind growth takes these lines, and census compares them with the count it held before. A \
                    commit at the edge of a shallow clone is left out. The exit status is 0 when it ran, and 2 when it \
                    could not run.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.repository, name: .long(.literal("repository")), placeholder: "owner/name", help: .init(abstract: "The repository the checkout is of."))
                Command::Command.Flag(\.json, name: .long(.literal("json")), help: .init(abstract: "Print one JSON object per target and commit, and one for the package."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let code: Swift.Int32
            do throws(Rule::Rule.Error) {
                guard let slug = Rule::Rule.Repository.Slug(repository) else { throw .configuration("--repository is owner/name") }
                let lines = try await Self.lines(at: try Rule.Application.Compose.path("."), of: slug, git: Git.Client())
                for line in json ? lines : lines.filter({ !$0["target"].isNull }) { print(line.serialize()) }
                code = 0
            } catch {
                Console.Output.error("rule codes growth: \(error)\n")
                code = 2
            }
            Process.Exit.normal(code)
        }
    }

    extension Rule.Application.Growth {
        package static func lines(
            at given: File.Path,
            of repository: Rule::Rule.Repository.Slug,
            git: Git.Client,
            state: @Sendable (Rule.Application.Lint.Growth.Issue, Swift.Int) async -> Rule.Application.Lint.Growth.Issue.State = {
                await Rule.Application.Lint.Growth.Issue.state(of: $0, at: $1)
            }
        ) async throws(Rule::Rule.Error) -> [JSON] {
            let judged = Rule.Application.Lint.Growth.judges(repository)
            let root: File.Path
            do throws(File.System.Canonical.Error) {
                root = try File.System.Canonical.resolve(given)
            } catch {
                throw .filesystem("cannot resolve \(given): \(error)")
            }
            var counts: [Swift.String: Swift.Int] = [:]
            var grown: [(commit: Git.Commit, parents: [Git.Object.ID], targets: Swift.Set<Swift.String>)] = []
            do throws(Git.Client.Error) {
                for path in try git.paths(at: root) {
                    guard let target = Rule.Application.Lint.Growth.target(of: path) else { continue }
                    counts[target, default: 0] += Rule.Application.Lint.Growth.lines(of: path, in: root) ?? 0
                }
                let prefix = Rule.Application.Lint.folder(of: "\(root)", in: try git.top(at: root))
                let shallow = try git.shallow(at: root)
                let parents = try git.parents(limit: commits, at: root)
                for commit in try git.commits(since: nil, limit: commits, at: root) {
                    let above = parents[commit.id] ?? []
                    if shallow, above.isEmpty { continue }
                    let targets = Rule.Application.Lint.Growth.growing(in: try git.patch(of: commit.id, at: root), prefix: prefix)
                    grown.append((commit, above, targets))
                }
            } catch {
                throw .unmeasured("cannot read the Git checkout at \(root): \(error)")
            }
            var lines = counts.sorted { $0.key < $1.key }.map { name, count in
                JSON.object([("target", .string(name)), ("lines", .number(count))])
            }
            for (commit, parents, targets) in grown {
                var issues: [JSON] = []
                for issue in targets.isEmpty ? [] : Rule.Application.Lint.Growth.Issue.named(in: commit.message) {
                    let held = judged ? await state(issue, Swift.Int(commit.time.seconds)) : .unread
                    issues.append(.object([("issue", .string("\(issue.repository)#\(issue.number)")), ("state", .string(held.rawValue))]))
                }
                lines.append(
                    .object([
                        ("commit", .string("\(commit.id)")), ("parents", .array(parents.map { .string("\($0)") })),
                        ("targets", .array(targets.sorted().map(JSON.string))), ("issues", .array(issues)),
                    ])
                )
            }
            lines.append(
                .object([
                    ("package", .string(repository.name)), ("targets", .number(counts.count)), ("commits", .number(grown.count)),
                    ("judged", .bool(judged)), ("allowance", .number(Rule.Application.Lint.Growth.Allowance.push.lines)),
                ])
            )
            return lines
        }
    }
#endif
