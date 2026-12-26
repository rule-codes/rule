#if Command
    import File_System
    import Git
    import Git_Client
    import JSON
    import Process
    import Rule
    import Rule_Sweep
    import Sweep
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Package {
        @Suite struct Test {
            @Test
            func `a resolve that reached its time limit is retried, and its report names the log's last line`() {
                #expect(Run.limited(.exited(code: 124)))
                #expect(Run.limited(.signaled(signal: 9)))
                #expect(!Run.limited(.exited(code: 1)))
                #expect(Run.last(in: "Fetching a\r\nComputed swift-syntax 604.0.0\n") == "Computed swift-syntax 604.0.0")
            }

            @Test
            func `a package that reaches a limit while it runs alone is red and named so`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-package-tests", key: "", suffix: "")
                let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-package-limit-"))"
                defer { Rule.Application.Sweep.remove(work) }
                try Rule.Application.Compose.make(work)
                try Rule.Application.Compose.write(#"[{"name": "slow", "sha": "0000000000000000000000000000000000000000"}]"#, at: "\(work)/heads.json")
                try Rule.Application.Compose.write("[]\n", at: "\(work)/graph.json")
                try Rule.Application.Compose.write(#"{"parts": [{"id": "windows-01", "tested": ["slow"], "members": ["slow"], "files": 1}]}"#, at: "\(work)/plan.json")
                var run = try Run(.init(platform: "windows", part: "windows-01", work: work, deadline: 3600))
                run.judge("slow", step: "build", run: (status: .signaled(signal: 9), text: "Compiling slow\n"), since: .now)
                #expect(run.results.map(\.state) == [.red])
                #expect(run.results.map(\.detail) == ["build reached its time limit while the package ran alone, after: Compiling slow"])
                #expect(run.attempts.map(\.kind) == [.limit])

                run.attempts = []
                _ = run.limit(1000)
                run.judge("slow", step: "build", run: (status: .signaled(signal: 9), text: "Compiling slow\n"), since: .now)
                #expect(run.results.last?.state == .notrun)
                #expect(run.attempts.map(\.kind) == [.memory])

                run.attempts = [.init(kind: .crashed, detail: "")]
                run.judge("slow", step: "build", run: (status: .exited(code: 139), text: ""), since: .now)
                #expect(run.results.last?.state == .red)
                #expect(run.results.last?.attempts?.map(\.kind) == [.crashed, .crashed])

                run.attempts = []
                run.judge("slow", step: "test", run: (status: .exited(code: 1), text: "✘ Test a() failed after 0.1 seconds with 1 issue.\n"), since: .now)
                #expect(run.results.last?.attempts == [.init(kind: .failed, detail: "✘ Test a() failed after 0.1 seconds with 1 issue.", tests: ["a()"])])

                run.attempts = []
                run.judge("slow", step: "build", run: (status: .exited(code: 1), text: "error: Failed to clone repository https://example.org/a\n"), since: .now)
                #expect(run.results.last?.state == .notrun)
                #expect(run.attempts.map(\.kind) == [.network])

                run.attempts = []
                for count in 1...3 {
                    run.say("slow", .notrun, "the resolve needed the network and failed", kind: .network)
                    let again = run.again("slow")
                    #expect(again == (count < 3))
                }
                #expect(run.results.last?.attempts?.map(\.kind) == [.network, .network, .network])
            }

            @Test
            func `a run for several device platforms gives each its own result with its own key, in its own folder`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-package-tests", key: "", suffix: "")
                let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-package-devices-"))"
                defer { Rule.Application.Sweep.remove(work) }
                try Rule.Application.Compose.make(work)
                try Rule.Application.Compose.write(#"[{"name": "a", "sha": "0000000000000000000000000000000000000000"}]"#, at: "\(work)/heads.json")
                try Rule.Application.Compose.write(
                    #"[{"name": "a", "sha": "0000000000000000000000000000000000000000", "class": "", "platforms": "", "target": "", "files": 1, "dependencies": [], "nested": [], "outside": []}]"#,
                    at: "\(work)/graph.json"
                )
                try Rule.Application.Compose.write(#"{"parts": [{"id": "devices-01", "tested": ["a"], "members": ["a"], "files": 1}]}"#, at: "\(work)/plan.json")
                var run = try Run(.init(platform: "ios,tvos", part: "devices-01", work: work, deadline: 3600))
                run.measuring = .init(graph: run.graph, version: "Swift version 6.4", machine: "m")
                run.say("a", .notrun, "the resolve needed the network and failed", kind: .network)
                #expect(run.results.map(\.platform) == ["ios", "tvos"])
                let again = run.again("a")
                #expect(again)
                #expect(run.results.isEmpty)
                run.platforms = ["ios"]
                run.say("a", .green, "built", proof: .builds(because: "a sweep of iOS builds and runs no test"))
                run.platforms = ["tvos"]
                run.say("a", .red, "error: no")
                run.platforms = ["ios", "tvos"]
                try run.record(since: .now)
                let ios = try Rule.Application.Sweep.lines("\(work)/ios/results-devices-01.jsonl").map { try Sweep.Result(json: $0) }
                let tvos = try Rule.Application.Sweep.lines("\(work)/tvos/results-devices-01.jsonl").map { try Sweep.Result(json: $0) }
                #expect(ios.map(\.state) == [.green])
                #expect(tvos.map(\.state) == [.red])
                let first = try #require(ios.first?.measurement)
                #expect(first != tvos.first?.measurement)
            }

            @Test
            func `only a manifest dump with no target is targetless`() {
                #expect(Run.targetless("warning: x\n{\"targets\":[]}"))
                #expect(!Run.targetless("{\"targets\":[{\"name\":\"A\"}]}"))
                #expect(!Run.targetless("error: no manifest"))
            }

            @Test
            func `a repository's address with and without .git leads to the same checkout`() {
                let mirrors = Run.mirrors(["rule-codes/oci-image"], in: "/w/fleet")["object"].array ?? []
                #expect(mirrors.map { Swift.String($0["original"]) } == ["https://github.com/rule-codes/oci-image", "https://github.com/rule-codes/oci-image.git"])
                #expect(mirrors.map { Swift.String($0["mirror"]) } == ["/w/fleet/oci-image", "/w/fleet/oci-image"])
            }

            @Test(arguments: [-1_073_741_819, -1_073_741_795, 132, 139] as [Swift.Int32])
            func `an exit code that states a crash is a crash, on Windows too`(code: Swift.Int32) {
                #expect(Run.crashed(.exited(code: code)))
            }

            @Test(arguments: [0, 1, 124, -1] as [Swift.Int32])
            func `an exit code the process chose is no crash`(code: Swift.Int32) {
                #expect(!Run.crashed(.exited(code: code)))
            }

            @Test(.timeLimit(.minutes(1)))
            func `a scratch folder that cannot be removed is not used again`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-package-tests", key: "", suffix: "")
                let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-package-scratch-"))"
                defer { Rule.Application.Sweep.remove(work) }
                let folder = "\(work)/b"
                #expect(try Run.clean(folder) == folder)
                try Rule.Application.Compose.make("\(folder)/checkouts")
                #expect(try Run.clean(folder, delete: { _ in }) == "\(folder)-1")
                #expect(try Run.clean(folder) == folder)
                #expect(!File.System.Stat.exists(at: try File.Path(folder)))
            }

            @Test(.timeLimit(.minutes(5)))
            func `linux-default builds each package with its own default traits: one that names the trait it uses is green, one that does not is red`() async throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-package-tests", key: "", suffix: "")
                let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-package-"))"
                defer { Rule.Application.Sweep.remove(work) }
                let fleet = "\(work)/fleet"
                let manifests = [
                    "a": """
                    // swift-tools-version: 6.1
                    import PackageDescription

                    let package = Package(
                        name: "a",
                        products: [.library(name: "A", targets: ["A"])],
                        traits: [.trait(name: "Extra")],
                        targets: [.target(name: "A")]
                    )
                    """,
                    "b": """
                    // swift-tools-version: 6.1
                    import PackageDescription

                    let package = Package(
                        name: "b",
                        products: [.library(name: "B", targets: ["B"])],
                        dependencies: [.package(url: "https://github.com/rule-codes/a", branch: "main")],
                        targets: [.target(name: "B", dependencies: [.product(name: "A", package: "a")])]
                    )
                    """,
                    "c": """
                    // swift-tools-version: 6.1
                    import PackageDescription

                    let package = Package(
                        name: "c",
                        products: [.library(name: "C", targets: ["C"])],
                        dependencies: [.package(url: "https://github.com/rule-codes/a", branch: "main", traits: ["Extra"])],
                        targets: [.target(name: "C", dependencies: [.product(name: "A", package: "a")])]
                    )
                    """,
                ]
                let sources = [
                    "a": "public func plain() -> Int { 1 }\n#if Extra\npublic func extra() -> Int { 2 }\n#endif\n",
                    "b": "import A\n\npublic func both() -> Int { plain() + extra() }\n",
                    "c": "import A\n\npublic func both() -> Int { plain() + extra() }\n",
                ]
                var heads: [Swift.String] = []
                for name in ["a", "b", "c"] {
                    let root = "\(fleet)/\(name)"
                    try Rule.Application.Compose.make("\(root)/Sources/\(name.uppercased())")
                    try Rule.Application.Compose.write(manifests[name] ?? "", at: "\(root)/Package.swift")
                    try Rule.Application.Compose.write(sources[name] ?? "", at: "\(root)/Sources/\(name.uppercased())/\(name).swift")
                    let path = try File.Path(root)
                    try Self.git(["init", "-q", "-b", "main"], at: path)
                    try Self.git(["add", "."], at: path)
                    try Self.git(["-c", "user.name=fixture", "-c", "user.email=fixture@example.com", "commit", "-q", "-m", "fixture"], at: path)
                    let sha = try Git.Client().head(at: path).description
                    heads.append(#"{"name": "\#(name)", "sha": "\#(sha)"}"#)
                }
                try Rule.Application.Compose.write("[\(heads.joined(separator: ", "))]\n", at: "\(work)/heads.json")
                try Rule.Application.Compose.write("[]\n", at: "\(work)/graph.json")
                try Rule.Application.Compose.write(
                    #"{"parts": [{"id": "linux-default-01", "tested": ["a", "b", "c"], "members": ["a", "b", "c"], "files": 3}]}"#,
                    at: "\(work)/plan.json"
                )

                var run = try Run(.init(platform: "linux-default", part: "linux-default-01", work: work, deadline: 1800))
                try await run.go()
                let states = Swift.Dictionary(uniqueKeysWithValues: run.results.map { ($0.name, $0.state) })
                #expect(states == ["a": .green, "b": .red, "c": .green])
                let detail = run.results.first { $0.name == "b" }?.detail ?? ""
                #expect(detail.contains("extra"))
                #expect(run.results.allSatisfy { $0.platform == "linux-default" })
            }

            @Test
            func `a package that a test resolves in a process of its own takes the sweep's checkouts`() async throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-package-tests", key: "", suffix: "")
                let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-package-nested-"))"
                defer { Rule.Application.Sweep.remove(work) }
                let files = [
                    "a-package-no-host-has": [
                        "Package.swift": """
                        // swift-tools-version: 6.1
                        import PackageDescription

                        let package = Package(name: "a-package-no-host-has", products: [.library(name: "A", targets: ["A"])], targets: [.target(name: "A")])
                        """,
                        "Sources/A/A.swift": "public let a = 1\n",
                    ],
                    "b": [
                        "Package.swift": """
                        // swift-tools-version: 6.1
                        import PackageDescription

                        let package = Package(name: "b", targets: [.testTarget(name: "BTests", exclude: ["Nested"])])
                        """,
                        "Tests/BTests/Nested/Package.swift": """
                        // swift-tools-version: 6.1
                        import PackageDescription

                        let package = Package(
                            name: "nested",
                            dependencies: [.package(url: "https://github.com/rule-codes/a-package-no-host-has", .upToNextMinor(from: "0.1.0"))]
                        )
                        """,
                        "Tests/BTests/BTests.swift": """
                        import Foundation
                        import Testing

                        @Test func resolves() throws {
                            let process = Process()
                            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
                            process.arguments = ["GIT_TERMINAL_PROMPT=0", "swift", "package", "--package-path", "\\(#filePath.dropLast("BTests.swift".count))Nested", "resolve"]
                            try process.run()
                            process.waitUntilExit()
                            #expect(process.terminationStatus == 0)
                        }
                        """,
                    ],
                ]
                var heads: [Swift.String] = []
                for (name, contents) in files {
                    let root = "\(work)/fleet/\(name)"
                    for (file, text) in contents {
                        try Rule.Application.Compose.make("\(root)/\(file.split(separator: "/").dropLast().joined(separator: "/"))")
                        try Rule.Application.Compose.write(text, at: "\(root)/\(file)")
                    }
                    let path = try File.Path(root)
                    try Self.git(["init", "-q", "-b", "main"], at: path)
                    try Self.git(["add", "."], at: path)
                    try Self.git(["-c", "user.name=fixture", "-c", "user.email=fixture@example.com", "commit", "-q", "-m", "fixture"], at: path)
                    heads.append(#"{"name": "\#(name)", "sha": "\#(try Git.Client().head(at: path))"}"#)
                }
                try Rule.Application.Compose.write("[\(heads.joined(separator: ", "))]\n", at: "\(work)/heads.json")
                try Rule.Application.Compose.write("[]\n", at: "\(work)/graph.json")
                try Rule.Application.Compose.write(
                    #"{"parts": [{"id": "linux-default-01", "tested": ["b"], "members": ["a-package-no-host-has", "b"], "files": 2}]}"#,
                    at: "\(work)/plan.json"
                )

                var run = try Run(.init(platform: "linux-default", part: "linux-default-01", work: work, deadline: 1800))
                try await run.go()
                #expect(run.results.map(\.state) == [.green], "\(run.results.map(\.detail))")
            }

            @Test(.timeLimit(.minutes(5)))
            func `a step the group's deadline stops is notrun, not red`() async throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-package-tests", key: "", suffix: "")
                let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-package-late-"))"
                defer { Rule.Application.Sweep.remove(work) }
                let root = "\(work)/fleet/slow"
                try Rule.Application.Compose.make("\(root)/Sources/Slow")
                try Rule.Application.Compose.write(
                    """
                    // swift-tools-version: 6.1
                    import Foundation
                    import PackageDescription

                    Thread.sleep(forTimeInterval: 90)
                    let package = Package(name: "slow", targets: [.target(name: "Slow")])
                    """,
                    at: "\(root)/Package.swift"
                )
                try Rule.Application.Compose.write("public func slow() -> Int { 1 }\n", at: "\(root)/Sources/Slow/slow.swift")
                let path = try File.Path(root)
                try Self.git(["init", "-q", "-b", "main"], at: path)
                try Self.git(["add", "."], at: path)
                try Self.git(["-c", "user.name=fixture", "-c", "user.email=fixture@example.com", "commit", "-q", "-m", "fixture"], at: path)
                let sha = try Git.Client().head(at: path).description
                try Rule.Application.Compose.write(#"[{"name": "slow", "sha": "\#(sha)"}]"#, at: "\(work)/heads.json")
                try Rule.Application.Compose.write("[]\n", at: "\(work)/graph.json")
                try Rule.Application.Compose.write(
                    #"{"parts": [{"id": "linux-default-01", "tested": ["slow"], "members": ["slow"], "files": 1}]}"#,
                    at: "\(work)/plan.json"
                )

                var run = try Run(.init(platform: "linux-default", part: "linux-default-01", work: work, deadline: 30))
                try await run.go()
                #expect(run.results.map(\.state) == [.notrun])
                #expect(run.results.map(\.detail) == ["the group's deadline came during resolve"])
            }

            @Test
            func `a deadline counts from the job's start when it is given`() {
                #expect(Rule.Application.Sweep.Package(deadline: 4200).left(now: 5000) == 4200)
                #expect(Rule.Application.Sweep.Package(deadline: 4200, started: 1000).left(now: 1600) == 3600)
                #expect(Rule.Application.Sweep.Package(deadline: 4200, started: 1000).left(now: 900) == 4200)
            }

            static func git(_ arguments: [Swift.String], at directory: File.Path) throws {
                let output = try Process.Spawn.run(
                    .init(executable: Git.Client.installed, arguments: ["-C", "\(directory)"] + arguments, stdout: .pipe, stderr: .pipe)
                )
                guard case .exited(0) = output.status else {
                    throw Rule.Error.repository(Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self))
                }
            }
        }
    }
#endif
