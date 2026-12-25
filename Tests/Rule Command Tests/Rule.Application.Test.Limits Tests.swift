#if Command
    #if os(Linux)
        import Kernel
        import Rule
        import Rule_Limits
        import Testing

        @testable import Rule_Command

        @Suite struct `Rule.Application.Test.Limits Tests` {
            static let manifest = """
                // swift-tools-version: 6.2
                import PackageDescription
                let package = Package(
                    name: "kit",
                    targets: [.target(name: "Kit"), .testTarget(name: "Kit Tests", dependencies: ["Kit"]), .testTarget(name: "Kit Live Tests")]
                )
                """

            static let suite = """
                import Kit
                import Testing
                @inline(never) func spin(_ rounds: Int) -> Int {
                    var value = 1
                    for index in 0..<rounds { value = (value &* 31 &+ index) ^ (value >> 3) }
                    return value
                }
                @Suite struct Kit_Tests {
                    @Test func quick() { #expect(1 + 1 == 2) }
                    @Test func `slow (a [b]*)`() { #expect(spin(600_000_000) != 1) }
                    @Test func waits() async throws { try await Nap().sleep(for: .milliseconds(300)) }
                    @Test func zz() {
                        var value = 1
                        while value != 0 { value = spin(100_000_000 + value & 1) | 1 }
                        #expect(value == 0)
                    }
                }
                """

            static let live = """
                import Testing
                @Test func waits() async throws { try await Task.sleep(for: .milliseconds(300)) }
                """

            @Test func `a run ended by the processor limit ran away, whatever time was measured`() {
                func ran(_ signal: Kernel.Signal.Number, for processor: Duration) -> Bool {
                    Rule.Application.Test.Limits.isRunaway(code: 128 + signal.rawValue, processor: processor, runaway: 3)
                }
                #expect(ran(.cpuLimit, for: .milliseconds(2889)))
                #expect(ran(.kill, for: .seconds(8)))
                #expect(!ran(.kill, for: .milliseconds(2889)))
                #expect(!ran(.segmentation, for: .seconds(8)))
                #expect(!Rule.Application.Test.Limits.isRunaway(code: 1, processor: .seconds(8), runaway: 3))
            }

            @Test(.timeLimit(.minutes(2)))
            func `a slow, a waiting and a runaway test and a sleep behind an alias are each found, and a live target is let be`() async throws {
                let root = "\(try Rule.Application.Test.Required.here(json: false).root)/.build/limits tests"
                Rule.Application.Sweep.remove(root)
                for directory in ["Sources/Kit", "Tests/Kit Tests", "Tests/Kit Live Tests"] { try Rule.Application.Compose.make("\(root)/\(directory)") }
                try Rule.Application.Compose.write(Self.manifest, at: "\(root)/Package.swift")
                try Rule.Application.Compose.write("public typealias Nap = ContinuousClock\n", at: "\(root)/Sources/Kit/Kit.swift")
                try Rule.Application.Compose.write(Self.suite, at: "\(root)/Tests/Kit Tests/Kit Tests.swift")
                try Rule.Application.Compose.write(Self.live, at: "\(root)/Tests/Kit Live Tests/Live Tests.swift")
                let built = try await Rule.Application.Sweep.Lint.run(["swift"] + Rule.Application.Test.Limits.build + ["--package-path", root])
                try #require(built.code == 0, "\(built.out)\(built.err)")

                let limits = Rule.Application.Test.Limits(root: root, json: false, runaway: 3)
                let (findings, code) = try await limits.measured(package: "kit", directories: ["."])

                #expect(code != 0)
                #expect(
                    findings.map { "\($0.code) \($0.subject) \($0.place.map { "\($0)" } ?? "-")" } == [
                        "S1 Kit Tests Tests/Kit Tests/Kit Tests.swift:11",
                        "T3 zz() Tests/Kit Tests/Kit Tests.swift:12",
                        "T2 slow (a [b]*) Tests/Kit Tests/Kit Tests.swift:10",
                        "T2 waits() Tests/Kit Tests/Kit Tests.swift:11",
                        "T1 kit -",
                    ]
                )
                #expect(findings.first { $0.subject == "waits()" }?.advice.contains("it waits") == true)
                #expect(findings.first { $0.subject == "slow (a [b]*)" }?.advice.contains("over the limit of 200 ms") == true)
            }
        }
    #endif
#endif
