#if Command
    import Tagged
    import Git
    import Rule
    import Rule_Counted
    import Testing

    @testable import Rule_Command

    @Suite
    struct `Rule.Application.Allocations+timeout Tests` {
        static let gate = """
            import Synchronization

            public final class Gate: Sendable {
                let stops = Atomic<Int>(0)

                public init() {}

                /// Ends each run that started before it.
                public func stop() {
                    stops.add(1, ordering: .releasing)
                }

                /// Runs until another thread calls `stop()`.
                public func run() {
                    let seen = stops.load(ordering: .acquiring)
                    while stops.load(ordering: .acquiring) == seen {}
                }
            }
            """

        @Test
        func `a timed-out call is taken out of the plan and not counted, as timed out`() {
            let library = Rule.Counted.Manifest.Library(product: "Gate", target: "Gate", path: "Sources/Gate")
            var counting = Rule.Application.Allocations.Counting(
                library: library,
                declarations: Rule.Counted.declarations(in: Self.gate),
                types: Rule.Counted.types(in: Self.gate),
                written: [],
                recorded: []
            )
            guard let run = counting.plan.calls.first(where: { $0.declaration == "Gate.run()" }) else {
                Issue.record("no call of Gate.run()")
                return
            }
            let unknown = counting.take(timedOut: [run.test, "a hand-written call"])
            #expect(unknown == ["a hand-written call"])
            #expect(!counting.plan.calls.contains { $0.test == run.test })
            #expect(counting.uncounted.contains { $0.declaration == "Gate.run()" && $0.reason == Rule.Counted.Refusal.timedOut })
        }

        @Test
        func `a growth test that stopped the run is taken out and not measured, as stopped`() {
            let source = """
                public enum Kit {
                    public static func sum(_ values: [Int]) -> Int { 0 }
                }
                """
            var counting = Rule.Application.Allocations.Counting(
                library: .init(product: "Kit", target: "Kit", path: "Sources/Kit"),
                declarations: Rule.Counted.declarations(in: source),
                types: Rule.Counted.types(in: source),
                written: [],
                recorded: []
            )
            guard let grown = counting.plan.growth.first else {
                Issue.record("no growth test of Kit.sum(_:)")
                return
            }
            let unknown = counting.take(stopped: "a hand-written call")
            let taken = counting.take(stopped: grown.test)
            #expect(!unknown)
            #expect(taken)
            #expect(counting.plan.growth.isEmpty)
            #expect(counting.plan.calls.count == 1)
            #expect(counting.unmeasured.map(\.reason) == [Rule.Counted.Refusal.stopped])
        }

        @Test
        func `a value whose initializer threw is made with the next throwing initializer`() {
            let source = """
                public struct Failure: Error {}
                public struct Token {
                    public init(name: String) throws(Failure) {}
                    public init(number: Int) throws(Failure) {}
                }
                public enum Kit {
                    public static func read(_ token: Token) -> Int { 0 }
                }
                """
            var counting = Rule.Application.Allocations.Counting(
                library: .init(product: "Kit", target: "Kit", path: "Sources/Kit"),
                declarations: Rule.Counted.declarations(in: source),
                types: Rule.Counted.types(in: source),
                written: [],
                recorded: []
            )
            guard let first = counting.plan.values.first(where: { $0.expression.hasPrefix("try! Token(name:") }) else {
                Issue.record("no value of Token from its first initializer: \(counting.plan.values.map(\.expression))")
                return
            }
            let again = counting.take(trapped: first.name)
            #expect(again)
            guard let second = counting.plan.values.first(where: { $0.expression.hasPrefix("try! Token(number:") }) else {
                Issue.record("no value of Token from its second initializer: \(counting.plan.values.map(\.expression))")
                return
            }
            #expect(counting.plan.calls.contains { $0.declaration == "Kit.read(_:)" })
            let last = counting.take(trapped: second.name)
            #expect(last)
            #expect(counting.uncounted.contains { $0.declaration == "Kit.read(_:)" && $0.reason == Rule.Counted.Refusal.threw })
        }

        @Test
        func `a value whose initializer threw on a short array is made with a longer one`() {
            let source = """
                public struct Failure: Error {}
                public struct Digest {
                    public init(bytes: [UInt8]) throws(Failure) {}
                }
                public enum Kit {
                    public static func read(_ digest: Digest) -> Int { 0 }
                }
                """
            var counting = Rule.Application.Allocations.Counting(
                library: .init(product: "Kit", target: "Kit", path: "Sources/Kit"),
                declarations: Rule.Counted.declarations(in: source),
                types: Rule.Counted.types(in: source),
                written: [],
                recorded: []
            )
            guard let short = counting.plan.values.first(where: { $0.maker != nil }) else {
                Issue.record("no value has a longer array after it")
                return
            }
            let first = counting.take(trapped: short.name)
            #expect(first)
            #expect(counting.plan.values.contains { $0.expression.contains("count: 32") })
            #expect(counting.plan.calls.contains { $0.declaration == "Kit.read(_:)" })
        }

        @Test(.timeLimit(.minutes(30)))
        func `a count run of a package with a call that blocks until stopped ends, and reports that call as timed out`() async throws {
            let root = "/tmp/rule-allocations-timeout-\(Swift.UInt.random(in: 0...Swift.UInt.max))"
            defer { Rule.Application.Sweep.remove(root) }
            let checkout = "\(root)/gate"
            try Rule.Application.Allocations.create("\(checkout)/Sources/Gate")
            let manifest = """
                // swift-tools-version: 6.4

                import PackageDescription

                let package = Package(
                    name: "gate",
                    platforms: [.macOS(.v27)],
                    products: [.library(name: "Gate", targets: ["Gate"])],
                    targets: [.target(name: "Gate")],
                    swiftLanguageModes: [.v6]
                )

                """
            try Rule.Application.Rename.write(manifest, to: Rule.Application.Compose.path("\(checkout)/Package.swift"))
            try Rule.Application.Rename.write(Self.gate, to: Rule.Application.Compose.path("\(checkout)/Sources/Gate/Gate.swift"))

            for step in [
                ["git", "-C", checkout, "init", "--initial-branch=main"],
                ["git", "-C", checkout, "add", "."],
                ["git", "-C", checkout, "-c", "user.name=test", "-c", "user.email=test@example.com", "commit", "--message=gate"],
            ] {
                let run = try await Rule.Application.Sweep.Lint.run(step)
                #expect(run.code == 0, "\(step): \(run.err)")
            }
            let scratch = "\(root)/build/allocations"
            try Rule.Application.Allocations.create("\(scratch)/.swiftpm/configuration")
            let mirrors = """
                {"object":[{"original":"https://github.com/rule-codes/gate","mirror":"\(checkout)"}],"version":1}
                """
            try Rule.Application.Rename.write(mirrors, to: Rule.Application.Compose.path("\(scratch)/.swiftpm/configuration/mirrors.json"))

            let command = Rule.Application.Allocations(build: "\(root)/build", count: true, path: checkout, limit: 5)
            var (source, countings) = try command.gathered()
            let settled = try await command.settled(&countings, source: source, scratch: scratch)

            guard case .ran = settled else {
                Issue.record("the count run did not run to its end: \(settled)")
                return
            }
            let uncounted = countings.flatMap(\.uncounted)
            #expect(uncounted.contains { $0.declaration == "Gate.run()" && $0.reason == Rule.Counted.Refusal.timedOut })
            #expect(countings.flatMap(\.results).contains { $0.call == "Gate.stop()" })
        }
    }
#endif
