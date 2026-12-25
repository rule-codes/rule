#if Command
    import Async_Fanout
    package import Command
    import Console
    import Environment
    import File_System
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition

    extension Rule.Application {
        package struct Workspace: Sendable, Command::Command.`Protocol` {
            package var workspace: Swift.String
            package var only: [Swift.String]
            package var derived: Swift.String
            package var into: Swift.String

            package init(workspace: Swift.String = "", only: [Swift.String] = [], derived: Swift.String = "", into: Swift.String = "") {
                self.workspace = workspace
                self.only = only
                self.derived = derived
                self.into = into
            }
        }
    }

    extension Rule.Application.Workspace {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "workspace",
                abstract: "Write an Xcode workspace's members and its one scheme from the checkouts beside it.",
                discussion: """
                    Run it when a repository or a target comes, goes or is renamed. It reads workspace.json in the \
                    <name>.xcworkspace folder and writes contents.xcworkspacedata and the shared scheme <name>. Every path is \
                    from the folder that holds the workspace. Each of "groups" lists the repositories with a Package.swift \
                    under its "folders", by name; with "isBeside" those directly beside the workspace; then its \
                    "members". A member without a Package.swift is left out, and so is a repository "omitted" names, \
                    with the reason in "why". The scheme builds each library and executable target, each executable \
                    product of a group with "isLinked", the "executables" and the app of each of "hosts" (an Xcode \
                    project and the name of its scheme and target). It runs in the configuration "run". It tests each \
                    test target but two kinds: one whose every test sits behind a trait that nothing here asks for, \
                    because it holds no test here, and one that "uncompiled" names with the trait it needs. What is \
                    asked for is read from the members' manifests and from those of the packages Xcode last resolved \
                    for the workspace. It builds nothing, and leaves a file that does not change alone, because Xcode \
                    reloads a workspace whose file has a new date. The exit status is 0, or 2 when something could not \
                    be read or written.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option<Self, Swift.String>.Many(
                    \.only,
                    name: .long(.literal("member")),
                    placeholder: "path",
                    help: .init(abstract: "Hold this package only, and others that are named so, in the last group. Repeat it.")
                )
                Command::Command.Option(
                    \.derived,
                    name: .long(.literal("derived-data")),
                    placeholder: "directory",
                    help: .init(abstract: "Xcode's derived data (default: ~/Library/Developer/Xcode/DerivedData).")
                )
                Command::Command.Option(
                    \.into,
                    name: .long(.literal("into")),
                    placeholder: "directory",
                    help: .init(abstract: "Write the files into this folder and leave the workspace alone.")
                )
                Command::Command.Positional<Self, Swift.String>(
                    \.workspace,
                    name: "workspace",
                    placeholder: "workspace",
                    help: .init(abstract: "The .xcworkspace folder.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                let outcome = try await written()
                for note in outcome.notes { Console.Output.error("rule codes workspace: \(note)\n") }
                print("\(outcome.members) members, \(outcome.builds) build entries, \(outcome.tests) test targets")
                for file in outcome.files { print("written: \(file)") }
            } catch {
                Console.Output.error("rule codes workspace: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        func written() async throws(Rule::Rule.Error) -> Outcome {
            let (only, folder) = (only, try Rule.Application.Rename.resolved(workspace))
            guard let last = "\(folder)".split(separator: "/").last, last.hasSuffix(".xcworkspace") else {
                throw .configuration("\(workspace) is not an .xcworkspace folder")
            }
            let name = Swift.String(last.dropLast(".xcworkspace".count))
            let root = Swift.String("\(folder)".dropLast(last.count + 1))
            let target = into.isEmpty ? "\(folder)" : into
            let derived = derived.isEmpty ? "\(Environment.read("HOME") ?? "")/Library/Developer/Xcode/DerivedData" : derived
            let (settings, groups) = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                let settings = try Rule::Rule.Composition.Workspace.Settings(at: try Rule.Application.Compose.path("\(folder)/workspace.json"))
                return (settings, try Rule::Rule.Composition.Workspace.Group.groups(settings, only: only, root: root))
            }
            var outcome = Outcome()
            var members: [Swift.String: Rule::Rule.Composition.Member] = [:]
            let locations = groups.flatMap(\.locations)
            for (location, member) in zip(locations, await Self.members(at: locations.map { "\(root)/\($0)" })) {
                members[location] = try member.get()
            }
            let resolved = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in try Self.resolved(name, in: derived) }
            if resolved == nil {
                outcome.notes.append("no resolution of \(name) in \(derived): only the members' asks for traits are read")
            }
            var fetched: [Rule::Rule.Composition.Member] = []
            for result in await Self.members(at: resolved ?? []) {
                switch result {
                case .success(let member): fetched.append(member)
                case .failure(let error): outcome.notes.append("its asks for traits are not read: \(error)")
                }
            }
            let (read, others) = (members, fetched)
            let files: [Swift.String]
            let made: Rule::Rule.Composition.Workspace
            (made, files) = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                let made = try Rule::Rule.Composition.Workspace(settings, groups: groups, members: read, fetched: others, root: root)
                let schemes = "\(target)/xcshareddata/xcschemes"
                try Rule.Application.Compose.make(schemes)
                var files: [Swift.String] = []
                for (file, text) in [("\(target)/contents.xcworkspacedata", made.contents), ("\(schemes)/\(name).xcscheme", made.scheme)] {
                    let path = try Rule.Application.Compose.path(file)
                    if File.System.Stat.exists(at: path), try Rule::Rule.Composition.text(at: path) == text { continue }
                    try Rule.Application.Compose.write(text, at: file)
                    files.append(file)
                }
                return (made, files)
            }
            outcome.members = made.groups.reduce(0) { $0 + $1.locations.count }
            outcome.builds = made.builds.count
            outcome.tests = made.tests.count
            outcome.files = files
            return outcome
        }

        static func members(at checkouts: [Swift.String]) async -> [Swift.Result<Rule::Rule.Composition.Member, Rule::Rule.Error>] {
            let base = "\(Environment.read("TMPDIR") ?? "/tmp")/rule-codes-workspace"
            return await Async.Fanout().map(checkouts) { checkout in
                do throws(Rule::Rule.Error) {
                    return .success(
                        try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                            let under = File.Directory(try Rule.Application.Compose.path(base))
                            let directory = File.Directory(try Rule.Application.Compose.path(checkout))
                            return try Rule::Rule.Composition.Member(
                                checkout: directory,
                                scratch: Rule.Application.Compose.scratch(of: directory, under: under),
                                cache: Rule.Application.Compose.manifests(under: under)
                            )
                        }
                    )
                } catch {
                    return .failure(error)
                }
            }
        }

        static func resolved(_ name: Swift.String, in derived: Swift.String) throws(Rule::Rule.Error) -> [Swift.String]? {
            guard File.System.Stat.exists(at: try Rule.Application.Compose.path(derived)) else { return nil }
            var found: [Swift.String]?
            for entry in try Rule.Application.Sweep.Graph.entries(of: derived).sorted() where entry.hasPrefix("\(name)-") {
                let folder = "\(derived)/\(entry)/SourcePackages"
                let state = try Rule.Application.Compose.path("\(folder)/workspace-state.json")
                guard File.System.Stat.exists(at: state) else { continue }
                let text = try Rule::Rule.Composition.text(at: state)
                let json: JSON
                do throws(JSON.Error) {
                    json = try JSON.parse(text)
                } catch {
                    throw .configuration("\(state) is not JSON: \(error)")
                }
                var checkouts = found ?? []
                for dependency in json["object"]["dependencies"].array ?? [] {
                    guard let subpath = Swift.String(dependency["subpath"] as JSON?) else { continue }
                    let checkout = "\(folder)/checkouts/\(subpath)"
                    if File.System.Stat.exists(at: try Rule.Application.Compose.path("\(checkout)/Package.swift")) { checkouts.append(checkout) }
                }
                found = checkouts
            }
            return found
        }
    }
#endif
