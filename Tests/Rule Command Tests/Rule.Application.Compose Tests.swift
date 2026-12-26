#if Command
    import File_System
    import Git
    import Git_Client
    import Package_Manager
    import Package_Manager_Model
    import Process
    import Rule
    import Rule_Composition
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Compose {
        @Suite struct Test {
            static func member(
                _ name: Package.Name,
                depending names: [Swift.String] = []
            )
                -> Rule.Composition.Member
            {
                .init(
                    name: name,
                    checkout: File.Directory("/checkouts/\(name)"),
                    entries: ["Package.swift", "Sources"],
                    manifest: .init(
                        name: "\(name)",
                        toolsVersion: .init(major: 6, minor: 4, patch: 0),
                        dependencies: names.map {
                            .init(source: .fileSystem(identity: .init($0), path: "/checkouts/\($0)"))
                        },
                        targets: [.init(name: .init(_unchecked: "\(name) target"), kind: .regular)]
                    )
                )
            }

            @Test
            func
                `a member that cannot find the module of a failed member is not built; one that fails alone is red`()
            {
                let members = [
                    Self.member("atom"), Self.member("molecule", depending: ["atom"]), Self.member("other"),
                ]
                var build = Rule.Application.Compose.Build()
                build.absorb(
                    [
                        .init(
                            member: "molecule",
                            inTests: false,
                            message:
                                "molecule/Sources/M.swift:1:8: error: Unable to resolve module dependency: 'Atom'"
                        ),
                        .init(
                            member: "atom",
                            inTests: false,
                            message: "atom/Sources/A.swift:1:21: error: cannot convert value"
                        ),
                        .init(
                            member: "other",
                            inTests: false,
                            message: "other/Sources/O.swift:1:8: error: Unable to resolve module dependency: 'Gone'"
                        ),
                    ],
                    among: members
                )
                #expect(
                    build.verdicts.map { "\($0.member) \($0.state.rawValue)" }.sorted() == [
                        "atom red", "molecule notbuilt", "other red",
                    ]
                )
                #expect(build.removed == ["atom", "molecule", "other"])
            }

            @Test func `a member whose tests fail stays, without its tests`() {
                let members = [Self.member("atom"), Self.member("molecule", depending: ["atom"])]
                var build = Rule.Application.Compose.Build()
                build.absorb(
                    [.init(member: "atom", inTests: true, message: "atom/Tests/T.swift:1:1: error: x")],
                    among: members
                )
                #expect(build.removed.isEmpty)
                #expect(build.untested == ["atom"])
                #expect(build.kept(members).map(\.tested) == [false, true])
            }

            @Test func `xcodebuild's failed commands name one project each`() {
                let output = """
                    ** TEST BUILD FAILED **

                    The following build commands failed:
                    \tSwiftCompile normal arm64 (in target 'B' from project 'dep')
                    \tSwiftEmitModule normal arm64 Emitting\\ module\\ for\\ B (in target 'B' from project 'dep')
                    \tLd /dd/Build/Products/Debug/Tool normal (in target 'Tool' from project 'tool kit')
                    (3 failures)
                    \tSwiftCompile normal arm64 (in target 'Late' from project 'late')
                    """
                let found = Rule.Application.Compose.failedCommands(in: output)
                #expect(found.map(\.project) == ["dep", "tool kit"])
                #expect(found.first?.command == "SwiftCompile normal arm64 (in target 'B' from project 'dep')")
            }

            @Test func `a manifest is read with a scratch path of its own, not the build folder of the checkout`() {
                let scratch = Rule.Application.Compose.scratch(
                    of: File.Directory("/checkouts/atom"),
                    under: File.Directory("/composition")
                )
                #expect(scratch == "/composition/scratch/atom")
            }

            @Test(.timeLimit(.minutes(1))) func `checkouts that exist are returned in the order stated, with the clones side by side`() async throws {
                let root = "/tmp/rule-compose-checkouts-\(Swift.Int.random(in: 0..<1_000_000))"
                var stated: [Swift.String] = []
                for name in ["c", "a", "b"] {
                    try Rule.Application.Allocations.create("\(root)/\(name)")
                    stated.append("\(try Rule.Application.Rename.resolved("\(root)/\(name)"))")
                }
                let found = try await Rule.Application.Compose.checkouts(of: stated, under: File.Directory(File.Path(root)))
                #expect(found.map { "\($0.path)" } == stated)
                #expect(Rule.Application.Compose.clones > 1)
            }

            @Test(.timeLimit(.minutes(1))) func `a repository given as its folder and as its name is named as given twice`() async throws {
                let root = "/tmp/rule-compose-twice-\(Swift.Int.random(in: 0..<1_000_000))"
                try Rule.Application.Allocations.create("\(root)/checkouts/atom")
                let error = await #expect(throws: Rule.Error.self) {
                    _ = try await Rule.Application.Compose.checkouts(
                        of: ["\(root)/checkouts/atom", "atom"],
                        under: File.Directory(File.Path(root))
                    )
                }
                guard case .configuration(let message) = error else {
                    Issue.record("\(error.map { "\($0)" } ?? "no error") is not a configuration error")
                    return
                }
                #expect(message.hasPrefix("atom is given twice: as \(root)/checkouts/atom and as atom"))
            }

            static func checkout(_ path: Swift.String, of origin: Swift.String) throws {
                let checkout = try Rule.Application.Compose.path(path)
                try Git.Client().initialize(at: checkout, worktree: .created)
                try Rule.Repository.Test.run(["remote", "add", "origin", origin], at: checkout)
            }

            @Test(arguments: ["apple-swift-nio", "swift-nio"])
            func `a folder of the original is not the fork that an address names, and a folder of the fork is`(name: Swift.String) throws {
                let root = "/tmp/rule-compose-original-\(Swift.Int.random(in: 0..<1_000_000))"
                defer { Rule.Application.Sweep.remove(root) }
                try Rule.Application.Compose.make(root)
                try Self.checkout("\(root)/original", of: "https://github.com/apple/swift-nio")
                try Self.checkout("\(root)/fork", of: "https://github.com/rule-forks/\(name)")
                let address = "https://github.com/rule-forks/\(name)"
                #expect(Rule.Application.Compose.isOriginal("\(root)/original", for: address))
                #expect(!Rule.Application.Compose.isOriginal("\(root)/fork", for: address))
                #expect(!Rule.Application.Compose.isOriginal("\(root)/original", for: nil))
                #expect(!Rule.Application.Compose.isOriginal("\(root)/original", for: "https://github.com/rule-codes/nio"))
            }

            @Test func `a list that gives the original where a member takes the fork of the same name is named`() throws {
                let root = "/tmp/rule-compose-named-\(Swift.Int.random(in: 0..<1_000_000))"
                defer { Rule.Application.Sweep.remove(root) }
                try Rule.Application.Compose.make(root)
                try Self.checkout("\(root)/original", of: "https://github.com/apple/swift-nio")
                try Self.checkout("\(root)/fork", of: "https://github.com/rule-forks/swift-nio")
                try Rule.Application.Compose.make("\(root)/server")
                try Rule.Application.Compose.write(
                    """
                    // swift-tools-version: 6.4

                    import PackageDescription

                    let package = Package(
                        name: "server",
                        dependencies: [.package(url: "https://github.com/rule-forks/swift-nio", branch: "main")],
                        targets: [.target(name: "Server")]
                    )

                    """,
                    at: "\(root)/server/Package.swift"
                )
                let user = try Rule.Composition.Member(checkout: File.Directory(try Rule.Application.Compose.path("\(root)/server")))
                var nio = Self.member("swift-nio")
                nio.checkout = File.Directory(try Rule.Application.Compose.path("\(root)/original"))
                let lines = Rule.Application.Compose.originals(among: [nio, user])
                #expect(lines.count == 1)
                #expect(lines.first?.contains("is a checkout of apple/swift-nio, and server takes rule-forks/swift-nio") == true)
                nio.checkout = File.Directory(try Rule.Application.Compose.path("\(root)/fork"))
                #expect(Rule.Application.Compose.originals(among: [nio, user]).isEmpty)
            }

            @Test(.timeLimit(.minutes(1))) func `a manifest is read while another build holds the build folder of the checkout`() async throws {
                let root = "/tmp/rule-compose-scratch-\(Swift.Int.random(in: 0..<1_000_000))"
                let checkout = "\(root)/gate"
                try Rule.Application.Allocations.create("\(checkout)/Sources/Gate")
                let manifest = """
                    // swift-tools-version: 6.4

                    import PackageDescription

                    let package = Package(
                        name: "gate",
                        products: [.library(name: "Gate", targets: ["Gate"])],
                        targets: [.target(name: "Gate")]
                    )

                    """
                try Rule.Application.Rename.write(manifest, to: Rule.Application.Compose.path("\(checkout)/Package.swift"))
                try Rule.Application.Allocations.create("\(checkout)/.build")
                let directory = File.Directory(try Rule.Application.Compose.path(checkout))
                let scratch = Rule.Application.Compose.scratch(of: directory, under: File.Directory(try Rule.Application.Compose.path(root)))
                let member = try Rule.Composition.Member(checkout: directory, scratch: scratch)
                #expect("\(member.manifest.name)" == "gate")
            }

            @Test(.timeLimit(.minutes(1))) func `a manifest that did not change is read from the manifests folder of the composition`() throws {
                let root = "/tmp/rule-compose-cache-\(Swift.Int.random(in: 0..<1_000_000))"
                let checkout = "\(root)/gate"
                try Rule.Application.Allocations.create("\(checkout)/Sources/Gate")
                let manifest = """
                    // swift-tools-version: 6.4

                    import PackageDescription

                    let package = Package(name: "gate", targets: [.target(name: "Gate")])

                    """
                try Rule.Application.Rename.write(manifest, to: Rule.Application.Compose.path("\(checkout)/Package.swift"))
                let directory = File.Directory(try Rule.Application.Compose.path(checkout))
                let under = File.Directory(try Rule.Application.Compose.path(root))
                let scratch = Rule.Application.Compose.scratch(of: directory, under: under)
                let cache = Rule.Application.Compose.manifests(under: under)
                let first = try Rule.Composition.Member(checkout: directory, scratch: scratch, cache: cache)
                let stored = try File.Directory.Contents.list(at: cache)
                let second = try Rule.Composition.Member(checkout: directory, scratch: scratch, cache: cache)
                #expect(stored.count == 1)
                #expect(first.manifest == second.manifest)
            }
        }
    }

    extension Rule.Application.Compose.Test {
        @Test
        func `a round's weights are read once, and nothing is deleted while the build runs`() throws {
            let folder = "/tmp/rule-compose-weights-\(Swift.Int.random(in: 0..<1_000_000))"
            try Rule.Application.Allocations.create("\(folder)/unreadable.json")
            try Rule.Application.Rename.write(
                #"{"time.swift-frontend.Lens-Lens.swift.wall": 1, "time.swift-frontend.Lens-Lens.swift.user": 2}"#,
                to: Rule.Application.Compose.path("\(folder)/first.json")
            )
            var counted: Swift.Set<Swift.String> = []
            let first = Rule.Application.Compose.measured(in: folder, counted: &counted)
            let second = Rule.Application.Compose.measured(in: folder, counted: &counted)
            #expect(first == [.init(module: "Lens", milliseconds: 2000)])
            #expect(second.isEmpty)
            let left = try Rule.Application.Sweep.Graph.entries(of: folder).sorted()
            #expect(left == ["first.json", "unreadable.json"])
        }

        @Test
        func `a member whose manifest is refused is left out and named, and the others stay`() {
            let members = [Self.member("alpha"), Self.member("beta", depending: ["alpha"]), Self.member("gamma")]
            var build = Rule.Application.Compose.Build()
            let text = "error: 'alpha': library product 'alpha (sources)' should not contain executable targets (it has 'Tool')"
            let refused = build.refuse(in: text, among: members)
            let again = build.refuse(in: text, among: members)
            #expect(refused)
            #expect(!again)
            #expect(build.kept(members).map(\.name) == ["gamma"])
            #expect(build.verdicts.map(\.member) == ["alpha", "beta"])
        }

        static func fork(_ name: Package.Name) -> Rule.Composition.Member {
            var member = Self.member(name)
            member.forked = true
            return member
        }

        @Test
        func `of two packages with one target name the fork is left out, and the others stay`() {
            let members = [Self.fork("apple-swift-nio-http2"), Self.fork("apple-swift-nio-extras")]
            var build = Rule.Application.Compose.Build()
            let text = "error: multiple packages ('apple-swift-nio-http2', 'swift-nio-http2') declare targets with a conflicting name: 'NIOHTTP2’; target names need to be unique"
            let left = build.part(in: text, among: members)
            #expect(left)
            #expect(build.kept(members).map(\.name) == ["apple-swift-nio-extras"])
            #expect(build.verdicts.allSatisfy { $0.detail.hasPrefix(Rule.Application.Compose.apart) })
        }

        @Test
        func `of two members whose versions exclude each other the fork is left out`() {
            let members = [Self.member("product"), Self.fork("vapor-vapor")]
            var build = Rule.Application.Compose.Build()
            let text =
                "error: Dependencies could not be resolved because 'product' depends on 'swift-syntax' 604.0.0..<605.0.0 and 'vapor-vapor' depends on 'swift-syntax' 602.0.0..<603.0.0."
            let left = build.part(in: text, among: members)
            #expect(left)
            #expect(build.kept(members).map(\.name) == ["product"])
        }

        @Test
        func `a fork leaves where another package takes its original, and the last tested one stays`() {
            let members = [Self.member("json"), Self.fork("swift-log")]
            let manifest =
                #".package(url: "https://github.com/apple/swift-log.git", from: "1.0.0"), .package(url: "https://github.com/rule-codes/json", branch: "main")"#
            var build = Rule.Application.Compose.Build()
            let left = build.part(beside: [manifest], among: members)
            #expect(left)
            #expect(build.kept(members).map(\.name) == ["json"])
            var alone = Rule.Application.Compose.Build()
            let none = alone.part(beside: [manifest], among: [Self.fork("swift-log")])
            #expect(!none)
        }

        #if !os(Windows)
            @Test(.timeLimit(.minutes(1)), arguments: [true, false])
            func `the event files of each test process keep a quiet run going, and are gathered when it is ended`(goesOn: Swift.Bool) async throws {
                let folder = "/tmp/rule-watchdog-\(Swift.Int.random(in: 0..<1_000_000_000))"
                defer { Rule.Application.Sweep.remove(folder) }
                let streams = "\(folder)/swiftpm-test-output-.a"
                try Rule.Application.Compose.make(streams)
                let writes = #"echo one >> "$2"; "#
                let body = goesOn ? "for i in 1 2 3 4 5 6 7 8; do \(writes)sleep 1; done" : "\(writes)sleep 100"
                let run = try await Rule.Application.Compose().run(
                    ["/bin/sh", "-c", #"/bin/sh -c "$0" sh --event-stream-output-path "$1"; true"#, body, "\(streams)/event-stream-0-A.jsonl"],
                    shown: "a test process that writes events",
                    in: File.Directory(try Rule.Application.Compose.path(folder)),
                    log: "\(folder)/log",
                    silence: .seconds(4),
                    watching: "\(folder)/log.events"
                )
                #expect((run.status == .exited(code: 0)) == goesOn)
                #expect(run.text.contains(Rule.Application.Compose.silent) != goesOn)
                #expect((Rule.CI.Command.text(atPath: "\(folder)/log.events")?.contains("one") ?? false) != goesOn)
            }
        #endif
    }
#endif
