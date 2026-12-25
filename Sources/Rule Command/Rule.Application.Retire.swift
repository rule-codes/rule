#if Command
    package import Command
    import Console
    import File_System
    import Process
    import Process_Current
    package import Rule
    import Rule_Rename

    extension Rule.Application {
        package struct Retire: Sendable, Command::Command.`Protocol` {
            package var directories: [Swift.String]
            package var logs: [Swift.String]
            package var renamed: [Swift.String]

            package init(directories: [Swift.String] = [], logs: [Swift.String] = [], renamed: [Swift.String] = []) {
                self.directories = directories
                self.logs = logs
                self.renamed = renamed
            }
        }
    }

    extension Rule.Application.Retire {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "retire",
                abstract: "Delete the forwarders that no build of the users warns at.",
                discussion: """
                    Each argument is a checkout's directory; only the Swift files Git tracks in it are written. \
                    --log names a file with a build's output (repeat it). A forwarder is a declaration marked \
                    @available(*, deprecated, renamed: "<new>") or @available(*, deprecated, message: "rewrite: <text>"), \
                    as the lint rule forwarder counts them. Each forwarder in the directories is deleted unless a warning \
                    in one of the logs names its old name and the same <new> or <text>. So the logs must cover every \
                    user of the packages, built with every trait on, on every platform, with deprecations as warnings: \
                    a use no log shows is a use the deletion breaks. --renamed names the output of rule codes rename run \
                    with those logs (repeat it): a site it printed as renamed no longer uses the old name, so it keeps \
                    no forwarder. An extension left empty goes, and so does a file \
                    left with nothing but imports. It builds nothing. The exit status is 0 when it ran, 2 when a file \
                    could not be read or written.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option<Self, Swift.String>.Many(
                    \.logs,
                    name: .long(.literal("log")),
                    placeholder: "file",
                    help: .init(abstract: "A file with a build's output; the forwarders its warnings name are kept. Repeat it.")
                )
                Command::Command.Option<Self, Swift.String>.Many(
                    \.renamed,
                    name: .long(.literal("renamed")),
                    placeholder: "file",
                    help: .init(abstract: "The output of rule codes rename; the sites it renamed keep no forwarder. Repeat it.")
                )
                Command::Command.Positional<Self, Swift.String>.Many(
                    \.directories,
                    name: "directories",
                    placeholder: "directory",
                    arity: .atLeast(1),
                    help: .init(abstract: "A checkout whose forwarders are deleted.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let code: Swift.Int32
            do throws(Rule::Rule.Error) {
                code = try outcome()
            } catch {
                Console.Output.error("rule codes retire: \(error)\n")
                code = 2
            }
            Process.Exit.normal(code)
        }

        package func outcome() throws(Rule::Rule.Error) -> Swift.Int32 {
            typealias Rename = Rule::Rule.Application.Rename
            guard !logs.isEmpty else {
                throw .configuration("give at least one --log: with no build output no use is known, and every forwarder would go")
            }
            var done: Swift.Set<Swift.String> = []
            for file in renamed {
                for line in try Rename.text(at: try Rename.resolved(file)).split(separator: "\n") where line.hasPrefix("renamed ") {
                    let place = line.dropFirst("renamed ".count).split(separator: ": ", maxSplits: 1).first.map(Swift.String.init)
                    if let place { done.insert(place) }
                }
            }
            var used: Swift.Set<Rule::Rule.Rename.Forwarder.Key> = []
            for log in logs {
                for site in Rule::Rule.Rename.Site.all(in: try Rename.text(at: try Rename.resolved(log))) {
                    var path = "\(site.path)"
                    do { path = "\(try Rename.resolved(path))" } catch {}
                    guard !done.contains("\(path):\(site.line):\(site.column)") else { continue }
                    used.insert(.init(site))
                }
            }
            var deleted = 0
            var kept = 0
            var written = 0
            var removed = 0
            for directory in directories {
                let root = try Rename.resolved(directory)
                for relative in try Rename.tracked(in: root) {
                    let path = "\(root)/\(relative)"
                    let before = try Rename.text(at: try Rename.path(path))
                    guard before.contains("deprecated") else { continue }
                    let retirement = Rule::Rule.Rename.retire(before, keeping: used)
                    for forwarder in retirement.deleted { print("deleted \(path):\(forwarder.line): \(forwarder.name)") }
                    for forwarder in retirement.kept { print("kept \(path):\(forwarder.line): \(forwarder.name), still used") }
                    deleted += retirement.deleted.count
                    kept += retirement.kept.count
                    guard !retirement.deleted.isEmpty else { continue }
                    if retirement.empty {
                        let file = try Rename.path(path)
                        do throws(File.System.Delete.Error) {
                            try File.System.Delete.delete(at: file)
                        } catch {
                            throw .filesystem("cannot delete \(path): \(error)")
                        }
                        removed += 1
                    } else {
                        try Rename.write(retirement.text, to: try Rename.path(path))
                        written += 1
                    }
                }
            }
            print("rule codes retire: \(deleted) forwarders deleted, \(kept) kept, \(written) files written, \(removed) files deleted")
            return 0
        }
    }
#endif
