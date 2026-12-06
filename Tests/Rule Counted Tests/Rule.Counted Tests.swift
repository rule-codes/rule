import Rule_Counted
import Rule_Model
import Testing

@Suite
struct `Rule.Counted Tests` {
    static let source = """
        extension Kit {
            public enum Mode: Sendable {
                case fast
                case slow(Int)
            }

            public struct Box: Sendable {
                public let size: Int
                public init(size: Int, mode: Kit.Mode) { self.size = size }
                public var doubled: Int { size * 2 }
                public func name(prefix: String) -> String { prefix }
                public static func make(_ count: UInt8) -> Box { Box(size: Int(count), mode: .fast) }
                public mutating func grow() -> Int { 0 }
                func hidden() -> Int { 0 }
                @available(*, deprecated, renamed: "doubled")
                public var twice: Int { doubled }
                public func parse() throws -> Int { 0 }
                public func map<T>(_ value: T) -> T { value }
                public func run(_ body: () -> Void) -> Int { 0 }
            }

            struct Internal {
                public static func secret() -> Int { 0 }
            }
        }

        public func top(_ flag: Bool) -> Int { 0 }

        extension Kit {
            public struct Shelf: Sendable {
                public init(_ boxes: [Box]) {}
                public init?(label: String) { nil }
                public var count: Int { 0 }
            }
        }
        """

    @Test
    func `public members are read, and hidden ones left out`() {
        let spelled = Rule.Counted.declarations(in: Self.source).map(\.spelled)
        #expect(spelled.contains("Kit.Box.init(size:mode:)"))
        #expect(spelled.contains("Kit.Box.doubled"))
        #expect(spelled.contains("Kit.Mode.fast"))
        #expect(spelled.contains("top(_:)"))
        #expect(!spelled.contains("Kit.Box.hidden()"))
        #expect(!spelled.contains("Kit.Box.twice"))
        #expect(!spelled.contains("Kit.Internal.secret()"))
        #expect(!spelled.contains("Kit.Mode.slow"))
    }

    @Test
    func `calls are written with values built outside the count`() {
        let plan = Rule.Counted.plan(Rule.Counted.declarations(in: Self.source))
        let calls = Dictionary(uniqueKeysWithValues: plan.calls.map { ($0.declaration, $0) })
        let values = Dictionary(uniqueKeysWithValues: plan.values.map { ($0.name, $0) })
        let doubled = calls["Kit.Box.doubled"]
        #expect(doubled?.expected == 0)
        let receiver = doubled?.uses.first.flatMap { values[$0] }
        #expect(receiver?.type == "Kit.Box")
        #expect(receiver?.expression.hasPrefix("Kit.Box(size: Self.") == true)
        #expect(calls["Kit.Box.name(prefix:)"]?.expected == 1)
        #expect(calls["Kit.Box.make(_:)"]?.expression.hasPrefix("Kit.Box.make(Self.") == true)
        #expect(calls["top(_:)"]?.expression.hasPrefix("top(Self.") == true)
        #expect(calls["Kit.Shelf.init(label:)"] != nil)
        let shelf = calls["Kit.Shelf.count"]?.uses.first.flatMap { values[$0] }
        let boxes = shelf?.uses.first.flatMap { values[$0] }
        #expect(boxes?.type == "[Kit.Box]")
        let refused = Dictionary(uniqueKeysWithValues: plan.refusals.map { ($0.declaration, $0.reason) })
        #expect(refused["Kit.Box.grow()"] == "mutating or consuming")
        #expect(calls["Kit.Box.parse()"]?.expression.hasPrefix("try? Self.") == true)
        #expect(refused["Kit.Box.map(_:)"] == "generic")
        #expect(refused["Kit.Box.run(_:)"] == "takes a closure")
    }

    @Test
    func `a suite is guarded by !DEBUG, counts with the counter, and names its struct after @Suite`() {
        let plan = Rule.Counted.plan(Rule.Counted.declarations(in: Self.source))
        let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: plan)
        let first = suite.text.split(separator: "\n").first.map(Swift.String.init) ?? ""
        #expect(first.hasPrefix("#if") && first.contains("!DEBUG"))
        #expect(suite.text.contains("Allocation.Count.measure"))
        #expect(suite.text.contains("@Suite(.serialized)\n    struct Allocations {"))
        #expect(suite.text.contains("let count = Self.calls { Benchmark.consume(top(Self."))
        #expect(suite.text.contains("#expect(count <= 1)"))
    }

    @Test
    func `a value the compiler refuses takes the calls that use it`() {
        let plan = Rule.Counted.plan(Rule.Counted.declarations(in: Self.source))
        let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: plan)
        guard let box = plan.values.first(where: { $0.type == "Kit.Box" }) else {
            Issue.record("no value of Kit.Box")
            return
        }
        let line = suite.owners.first { $0.value == box.name }?.key ?? 0
        let output = "/x/Tests/Kit Tests/Kit Allocations Tests.swift:\(line):20: error: cannot find 'Kit' in scope\n"
        let outcome = Rule.Counted.Outcome.build(output, file: "Kit Allocations Tests.swift", suite: suite)
        #expect(outcome.failed == [box.name])
        #expect(!outcome.elsewhere)
        let kept = plan.removing(values: outcome.failed, calls: [])
        #expect(!kept.calls.contains { $0.declaration == "Kit.Box.doubled" })
        #expect(kept.calls.contains { $0.declaration == "top(_:)" })
        #expect(!kept.values.contains { $0.name == box.name })
    }

    @Test
    func `each call's printed count is read, and a run that stopped names its call`() {
        let plan = Rule.Counted.plan(Rule.Counted.declarations(in: Self.source))
        let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: plan)
        let name = plan.calls.first { $0.declaration == "Kit.Box.name(prefix:)" }?.test ?? ""
        let top = plan.calls.first { $0.declaration == "top(_:)" }?.test ?? ""
        #expect(suite.text.contains("print(\"counted\\t\(name)\\t\\(count)\\t1\")"))
        let output = """
            ◇ Test "\(name)" started.
            counted\t\(name)\t3\t1
            ✘ Test "\(name)" failed after 0.001 seconds with 1 issue.
            ◇ Test "\(top)" started.
            """
        let outcome = Rule.Counted.Outcome.run(output, file: "Kit Allocations.swift", suite: suite)
        #expect(outcome.counted[name] == 3)
        #expect(outcome.crashed == top)
    }

    @Test
    func `the scratch package names the counted package by URL, with a test target for each library`() {
        let manifest = """
            let package = Package(
                name: "kit",
                products: [
                    .library(name: "Kit", targets: ["Kit Core"]),
                ],
                targets: [
                    .target(name: "Kit Core", path: "Sources/Core"),
                ]
            )
            """
        let libraries = Rule.Counted.Manifest(manifest).libraries
        #expect(Rule.Counted.Manifest(manifest).name == "kit")
        #expect(libraries.map(\.target) == ["Kit Core"])
        #expect(libraries.map(\.product) == ["Kit"])
        #expect(libraries.map(\.path) == ["Sources/Core"])
        let scratch = Rule.Counted.Scratch.manifest(package: "kit", libraries: libraries)
        #expect(scratch.contains(".package(url: \"https://github.com/rule-codes/kit\", branch: \"main\"),"))
        #expect(scratch.contains("name: \"Kit Core Allocations\","))
        #expect(scratch.contains(".product(name: \"Kit\", package: \"kit\"),"))
        #expect(scratch.contains(".product(name: \"Apple Darwin Memory\", package: \"apple-darwin\", condition: .when(platforms: [.macOS])),"))
    }
}
