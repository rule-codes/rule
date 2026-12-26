#if Command
    #if os(Linux)
        import Git
        import Rule
        import Rule_Break
        import Rule_Coverage
        import Rule_Limits
        import Rule_Reason
        import Testing

        @testable import Rule_Command

        @Suite struct `Rule.Application.Break Tests` {
            static let manifest = """
                // swift-tools-version: 6.2
                import PackageDescription
                let package = Package(
                    name: "shapes",
                    products: [.library(name: "Shapes", targets: ["Shapes", "CShapes"])],
                    targets: [.target(name: "Shapes", dependencies: ["CShapes"]), .target(name: "CShapes"), .testTarget(name: "Shapes Tests", dependencies: ["Shapes"])]
                )
                """

            static let source = """
                public enum Side { case left(Int), right(Int) }
                extension Side {
                    public static func same(_ first: Self, _ second: Self) -> Bool {
                        switch (first, second) {
                        case (.left(let first), .left(let second)): return first == second
                        case (.right(let first), .right(let second)): return first == second
                        default: return false
                        }
                    }
                    public static func isLong(_ length: Int) -> Bool {
                        guard length > 10 else { return false }; return true
                    }
                    public static func doubled(_ value: Int) -> Int {
                        let doubled = value * 2
                        precondition(value >= 0, "a length is zero or more, not \\(value)")
                        return doubled
                    }
                    public static func least(_ value: Int) -> Int {
                        precondition(value != 7, "never tested")
                        return value
                    }
                    public static func refused(_ value: Int) -> Int {
                        if value > 3 {
                            let more = value + 1
                            preconditionFailure("\\(more) is too much")
                        }
                        return value
                    }
                    static func stop(_ value: Int) -> Never { preconditionFailure("too much") }
                    public static func small(_ value: Int) -> Int {
                        if value < 100 { return value }
                        stop(value)
                    }
                    public static func picked(_ value: Int?) -> Int {
                        value ?? 7
                    }
                    public init(_ value: Int) {
                        if value < 0 { self = .left(value); return }
                        self = .right(value)
                    }
                    public static func halved(_ value: Int) -> Int { value / 2 }
                    public static func isWide(_ width: Int) -> Bool { guard width > 20 else { return false }; return true }
                }
                """

            static let tests = """
                import Foundation
                import Shapes
                import Testing
                @Suite struct `Side Tests` {
                    @Test func same() {
                        #expect(Side.same(.left(1), .left(1)) && !Side.same(.left(1), .left(2)))
                        #expect(Side.same(.right(1), .right(1)) && !Side.same(.right(1), .right(2)))
                    }
                    @Test func isLong() { #expect(Side.isLong(20) && !Side.isLong(5)) }
                    @Test func isWide() { #expect(Side.isWide(30) && !Side.isWide(5)) }
                    @Test func doubled() async {
                        #expect(Side.doubled(0) == 0 && Side.doubled(4) == 8)
                        await #expect(processExitsWith: .failure) { _ = Side.doubled(-1) }
                    }
                    @Test func refused() async {
                        #expect(Side.refused(3) == 3)
                        await #expect(processExitsWith: .failure) { _ = Side.refused(4) }
                    }
                    @Test func small() async {
                        #expect(Side.small(99) == 99)
                        await #expect(processExitsWith: .failure) { _ = Side.small(100) }
                    }
                    @Test func picked() { #expect(Side.picked(3) == 3) }
                    @Test func start() { #expect(Side.same(.init(-1), .left(-1)) && Side.same(.init(0), .right(0))) }
                    @Test func unsteady() { #expect(ProcessInfo.processInfo.environment["RULE_BREAK"] == nil || Bool.random()) }
                    #if DEBUG
                        @Test func halved() { #expect(Side.halved(4) == 2) }
                    #endif
                }
                """

            @Test(.timeLimit(.minutes(5)))
            func `only a real gap is reported: not what the compiler refuses, what only a debug build tests, or what a random failure hides`() async throws {
                let root = "\(try Rule.Application.Test.Required.here(json: false).root)/.build/break tests/shapes"
                Rule.Application.Sweep.remove(root)
                for directory in ["Sources/Shapes", "Tests/Shapes Tests"] { try Rule.Application.Compose.make("\(root)/\(directory)") }
                try Rule.Application.Compose.write(Self.manifest, at: "\(root)/Package.swift")
                try Rule.Application.Compose.write(Self.source, at: "\(root)/Sources/Shapes/Side.swift")
                try Rule.Application.Compose.make("\(root)/Sources/CShapes/include")
                try Rule.Application.Compose.write("int shapes(void);\n", at: "\(root)/Sources/CShapes/include/shapes.h")
                try Rule.Application.Compose.write("int shapes(void) { return 1; }\n", at: "\(root)/Sources/CShapes/shapes.c")
                try Rule.Application.Compose.write(Self.tests, at: "\(root)/Tests/Shapes Tests/Side Tests.swift")

                var trial = try Rule.Application.Break.Trial(root: root, build: "\(root)/.build", bodies: false)
                let regions = try await trial.regions()
                #expect(regions.unrun.map(\.start.line).reduce(into: []) { if $0.last != $1 { $0.append($1) } } == [7, 18, 19, 35])

                let breaks = Rule::Rule.Break.Source(Self.source, file: "Sources/Shapes/Side.swift").breaks
                let place = try #require(breaks.first { $0.change == "`length > 10`: > became >=" }?.place)
                let agreed = try #require(breaks.first { $0.change == "`width > 20`: > became >=" }?.place)
                let writer = try #require(Rule::Rule.Reason.Job(1))
                trial.reasons = [
                    .init(place: place, claim: .unnoticeable, text: "unread", writer: writer, reader: nil),
                    .init(place: agreed, claim: .unnoticeable, text: "20 never comes", writer: writer, reader: .init(2)),
                ]
                let outcome = try await trial.tried(regions.all)
                #expect(outcome.reasoned.map(\.1) == ["20 never comes"])
                #expect(outcome.judged.fault(at: place) == .unread)
                #expect(outcome.unnoticed.map { "\($0.position.line) \($0.change)" } == ["11 `length > 10`: > became >="])
                #expect(outcome.refused.map(\.change) == ["`stop(value)` deleted"])
                #expect(outcome.builds == 2)
                #expect(outcome.noticed == 10)
                #expect(outcome.debug.noticed == 1)
                #expect(outcome.debug.builds == 1)
                #expect(outcome.unsteady.map { "\($0.0.name) \($0.1)" } == ["unsteady() release", "unsteady() debug"])
            }

            @Test func `a name of another module does not count as a use, and one in the tests does`() {
                let named = "struct Side { var kind: String { fail() } }\nlet context = Context(debugDescription: \"found \\(kind)\")"
                func changes(_ tests: [Swift.String]) -> [Swift.String] {
                    let trial = Rule.Application.Break.Trial(
                        root: "/shapes",
                        build: "",
                        bodies: false,
                        manifest: "",
                        sources: ["Sources/Shapes/Side.swift": named, "Sources/Shapes More/Node.swift": "func log(_ node: Node) { print(node.kind) }"],
                        tests: tests,
                        libraries: [("Shapes", "/shapes/Sources/Shapes"), ("Shapes More", "/shapes/Sources/Shapes More")]
                    )
                    return trial.read().flatMap(\.source.breaks).filter { $0.kind != .body }.map(\.change)
                }
                #expect(changes([]) == ["`print(node.kind)` deleted"])
                #expect(changes(["#expect(side.kind == \"side\")"]) == ["`print(node.kind)` deleted", "`fail()` returned \"\""])
            }

            static func isAlive(_ process: Swift.Substring) async throws -> Swift.Bool {
                try await Rule.Application.Sweep.Lint.run(["bash", "-c", "grep -q '^State:.[^ZX]' /proc/$0/status 2>/dev/null", "\(process)"]).code == 0
            }

            @Test func `a run ends each process it started, one with its own session or without its environment too, and no other`() async throws {
                let started = try await Rule.Application.Sweep.Lint.run(["bash", "-c", "sleep 50 > /dev/null 2>&1 & echo $!"])
                let other = try #require(started.out.split(separator: "\n").first)
                let program = "sleep 50 > /dev/null 2>&1 & echo $!; setsid sleep 50 > /dev/null 2>&1 & echo $!; env -i sleep 50 > /dev/null 2>&1 & echo $!; sleep 0.2; exit 3"
                let times = "\(try Rule.Application.Test.Required.here(json: false).root)/.build/break tests/times-of-processes"
                try Rule.Application.Compose.make("\(try Rule.Application.Test.Required.here(json: false).root)/.build/break tests")
                let ended = try await Rule.Application.Break.Timed.run(["bash", "-c", program], times: times, contained: true)
                #expect(ended.code == 3)
                let left = ended.output.split(whereSeparator: \.isWhitespace).filter { Swift.Int($0) != nil }
                #expect(left.count == 3)
                for process in left { #expect(try await !Self.isAlive(process)) }
                #expect(try await Self.isAlive(other))
                _ = try await Rule.Application.Sweep.Lint.run(["kill", "\(other)"])
            }

            @Test func `a push reads one line for each unnoticed change, and their number`() {
                let found = Rule::Rule.Break.Source("func a() {\n    if ready { go() }\n    stop()\n}", file: "Sources/Side.swift").breaks.filter { $0.kind != .body }
                #expect(
                    Rule.Application.Break.Trial.pushed(found) == [
                        "Sources/Side.swift:2: `ready` negated", "Sources/Side.swift:2: `go()` deleted", "Sources/Side.swift:3: `stop()` deleted",
                        "3 changes on changed lines that no test notices",
                    ]
                )
                #expect(Rule.Application.Break.Trial.pushed([]) == ["0 changes on changed lines that no test notices"])
            }

            @Test func `a run that a limit ended is stopped, and any other failure has noticed the break`() {
                #expect([0, 69].map(Rule.Application.Break.Verdict.init(code:)) == [.unnoticed, .unnoticed])
                #expect([124, 137, 152].map(Rule.Application.Break.Verdict.init(code:)) == [.stopped, .stopped, .stopped])
                #expect([1, 132].map(Rule.Application.Break.Verdict.init(code:)) == [.noticed, .noticed])
            }
        }
    #endif
#endif
