#if Command
    import File_System
    import Git_Client
    import Package_Manager
    import Package_Manager_Model
    import Process
    import Rule
    import Rule_Composition
    import Sweep
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep {
        @Suite struct Test {
            #if !os(Windows)
                @Test(.timeLimit(.minutes(1)))
                func `a run that writes no output is stopped with its children, and one that writes runs to its end`() async throws {
                    let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-silence-tests", key: "", suffix: "")
                    let directory = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-silence-"))"
                    try Rule.Application.Compose.make(directory)
                    defer { Rule.Application.Sweep.remove(directory) }
                    let tool = Rule.Application.Compose(platform: "linux", configuration: "debug")
                    let folder = File.Directory(try Rule.Application.Compose.path(directory))
                    let silent = try await tool.run(
                        ["/bin/sh", "-c", "echo started; sleep 120 & sleep 120"],
                        shown: "a silent run",
                        in: folder,
                        log: "\(directory)/silent.log",
                        timeout: .seconds(100),
                        silence: .seconds(4)
                    )
                    #expect(silent.status == .signaled(signal: 9))
                    #expect(Rule.Application.Sweep.Part.Run.silent(silent.text))
                    #expect(silent.text.hasPrefix("started"))
                    let writing = try await tool.run(
                        ["/bin/sh", "-c", "for i in 1 2 3 4; do echo $i; sleep 2; done; exit 3"],
                        shown: "a run that writes",
                        in: folder,
                        log: "\(directory)/writing.log",
                        timeout: .seconds(100),
                        silence: .seconds(4)
                    )
                    #expect(writing.status == .exited(code: 3))
                    #expect(!Rule.Application.Sweep.Part.Run.silent(writing.text))
                }

                @Test
                func `a command gets the same environment at every depth of nested runs`() async throws {
                    let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-environment-tests", key: "", suffix: "")
                    let directory = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-environment-"))"
                    try Rule.Application.Compose.make(directory)
                    defer { Rule.Application.Sweep.remove(directory) }
                    let tool = Rule.Application.Compose(platform: "linux", configuration: "debug")
                    let folder = File.Directory(try Rule.Application.Compose.path(directory))
                    for silence in [Duration.seconds(30), nil] {
                        let run = try await tool.run(
                            ["/usr/bin/env"],
                            shown: "env",
                            in: folder,
                            log: "\(directory)/env.log",
                            timeout: .seconds(30),
                            silence: silence
                        )
                        let names = run.text.split(separator: "\n").map { $0.prefix { $0 != "=" } }
                        #expect(run.status == .exited(code: 0))
                        #expect(!names.contains("_"))
                        #expect(!names.contains("SHLVL"))
                    }
                }
            #endif

            @Test
            func `a hung run names the last test that started, and the repository whose tests list it`() {
                let xctest = """
                    Test Case 'Parser.testFirst' started at 2026-12-16 11:00:00.000
                    Test Case 'Parser.testFirst' passed (0.001 seconds)
                    Test Case 'Parser.testHangs' started at 2026-12-16 11:00:00.002
                    """
                #expect(Rule.Application.Sweep.Part.Run.started(in: xctest) == "Parser.testHangs")
                let testing = """
                    ◇ Suite Reader started.
                    ◇ Test reads() started.
                    ✔ Test reads() passed after 0.001 seconds.
                    ◇ Test waits() started.
                    """
                #expect(Rule.Application.Sweep.Part.Run.started(in: testing) == "waits()")
                #expect(Rule.Application.Sweep.Part.Run.started(in: "Building for debugging...") == nil)
                let chunk: [(name: Swift.String, modules: [Swift.String])] = [("json", ["JSON_Tests"]), ("yaml", ["YAML_Tests"])]
                let listed = ["JSON_Tests.Parser/testFirst", "JSON_Tests.Parser/testHangs", "YAML_Tests.Reader/waits()", "JSON_Tests.Writer/writes()"]
                #expect(Rule.Application.Sweep.Part.Run.place(of: "Parser.testHangs", among: chunk, listed: listed)?.name == "json")
                #expect(Rule.Application.Sweep.Part.Run.place(of: "waits()", among: chunk, listed: listed)?.name == "yaml")
                #expect(Rule.Application.Sweep.Part.Run.place(of: "unknown()", among: chunk, listed: listed) == nil)
            }

            @Test
            func `a head is read with the organization that holds it, and one that names none is of rule-codes`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-heads-tests", key: "", suffix: "")
                let file = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-heads-")).json"
                try Rule.Application.Compose.write(
                    """
                    [{"name": "cloudflare", "owner": "rule-interfaces", "sha": "aeddc88"}, {"name": "json", "sha": "3c905cd"}]
                    """,
                    at: file
                )
                defer { Rule.Application.Sweep.remove(file) }
                let heads = try Rule.Application.Sweep.heads(file)
                #expect(heads["cloudflare"] == .init(sha: "aeddc88", owner: "rule-interfaces"))
                #expect(heads["json"] == .init(sha: "3c905cd", owner: "rule-codes"))
            }

            @Test(.timeLimit(.minutes(1)))
            func `a part holds the closure across organizations, and compose does not refuse it`() async throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-graph-tests", key: "", suffix: "")
                let fleet = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-graph-"))"
                defer { Rule.Application.Sweep.remove(fleet) }
                let manifests = [
                    "census": #".package(url: "https://github.com/rule-interfaces/github.git", branch: "main"),"#,
                    "github": #".package(url: "https://github.com/rule-codes/email", branch: "main"),"#,
                    "email": #".package(url: "https://github.com/apple/swift-nio.git", from: "2.0.0"),"#,
                ]
                for (name, line) in manifests {
                    try Rule.Application.Compose.make("\(fleet)/\(name)")
                    try Rule.Application.Compose.write("// swift-tools-version: 6.4\n\(line)\n", at: "\(fleet)/\(name)/Package.swift")
                }
                let nodes = try await Rule.Application.Sweep.Graph.nodes(
                    fleet: fleet,
                    heads: [
                        "census": .init(sha: "a09faa3", owner: "rule-works"),
                        "github": .init(sha: "1", owner: "rule-interfaces"),
                        "email": .init(sha: "2"),
                    ],
                    inventory: .init(rows: [])
                )
                let plan = Rule.Composition.Plan(nodes: nodes, budget: 1, tested: ["census"], prefix: "linux")
                #expect(plan.parts.map { $0.members } == [["census", "email", "github"]])

                var members: [Rule.Composition.Member] = []
                for name in plan.parts[0].members {
                    members.append(
                        .init(
                            name: .init(_unchecked: name),
                            checkout: File.Directory(File.Path("\(fleet)/\(name)")),
                            entries: ["Package.swift"],
                            manifest: .init(name: .init(_unchecked: name), toolsVersion: .init(major: 6, minor: 4, patch: 0), dependencies: [], targets: [])
                        )
                    )
                }
                let part = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-part-"))"
                defer { Rule.Application.Sweep.remove(part) }
                try Rule.Application.Compose.make("\(part)/.build/checkouts/swift-nio")
                try Rule.Application.Compose.write(
                    #".package(url: "https://github.com/apple/swift-system", from: "1.0.0"),"#,
                    at: "\(part)/.build/checkouts/swift-nio/Package.swift"
                )
                let directory = File.Directory(try File.Path(part))
                #expect(throws: Never.self) { try Rule.Application.Compose.refuse(fetched: directory, naming: members) }

                try Rule.Application.Compose.make("\(part)/.build/checkouts/keychain")
                try Rule.Application.Compose.write(
                    manifests["github"] ?? "",
                    at: "\(part)/.build/checkouts/keychain/Package.swift"
                )
                #expect(throws: Rule.Error.self) { try Rule.Application.Compose.refuse(fetched: directory, naming: members) }
            }

            @Test
            func `a fetch the server refused without a sign-in is no failure of the machine or the network`() {
                for message in [
                    "fatal: could not read Username for 'https://github.com': No such device or address",
                    "fatal: Cannot prompt because user interactivity has been disabled.",
                ] {
                    let error = Rule.Application.Sweep.text(
                        .command(arguments: ["fetch"], termination: .exited(code: 128), stdout: [], stderr: Swift.Array(message.utf8))
                    )
                    #expect(error == "git fetch: \(message)")
                    #expect(Rule.Application.Sweep.unfetched(error).map(\.kind) == [.failed])
                }
                let lost = Rule.Application.Sweep.unfetched("fatal: unable to access 'https://github.com/a/b/': Could not resolve host: github.com")
                #expect(lost.map(\.kind) == Swift.Array(repeating: .network, count: Rule.Application.Sweep.tries))
            }
        }
    }
#endif
