#if Command
    import File_System
    import Rule
    import Rule_Counted
    import Testing

    @Suite
    struct `Rule.Counted.Growth Tests` {
        static let source = """
            extension Kit {
                public struct Box: Sendable, Hashable {
                    public init(size: Int) {}
                }

                public struct Shelf: Sendable {
                    public init(_ boxes: [Box]) {}
                    public func count(of word: String) -> Int { 0 }
                    public func tally(_ numbers: Set<Int>) -> Int { 0 }
                    public func index(_ names: [String: Box]) -> Int { 0 }
                    public func unique(_ boxes: Set<Box>) -> Int { 0 }
                    public func bytes(_ data: Set<UInt8>) -> Int { 0 }
                    public func flag(_ on: Bool) -> Int { 0 }
                    public func defaulted(_ words: [String] = []) -> Int { 0 }
                }

                public struct Path: Sendable, ExpressibleByStringLiteral, ExpressibleByArrayLiteral {
                    public init(stringLiteral value: String) {}
                    public init(arrayLiteral elements: Int...) {}
                }
            }
            """

        static var plan: Rule.Counted.Plan { Rule.Counted.plan(Rule.Counted.declarations(in: source)) }

        @Test
        func `a collection or string parameter is measured at n and 2n elements`() throws {
            let growth = Dictionary(uniqueKeysWithValues: Self.plan.growth.map { ($0.declaration, $0) })
            let n = Rule.Counted.Growth.size
            let shelf = try #require(growth["Kit.Shelf.init(_:)"])
            #expect(shelf.small.expression.hasPrefix("Kit.Shelf(Self."))
            let names = Dictionary(uniqueKeysWithValues: Self.plan.values.map { ($0.name, $0.expression) })
            let small = try #require(shelf.small.uses.compactMap { names[$0] }.first)
            let large = try #require(shelf.large.uses.compactMap { names[$0] }.first)
            #expect(small.hasSuffix("count: \(n))"))
            #expect(large.hasSuffix("count: \(2 * n))"))
            #expect(small.hasPrefix("Swift.Array(repeating: Self."))
            let word = try #require(growth["Kit.Shelf.count(of:)"])
            let strings = word.small.uses.compactMap { names[$0] } + word.large.uses.compactMap { names[$0] }
            #expect(strings.contains("Swift.String(repeating: \"a\", count: \(n))"))
            #expect(strings.contains("Swift.String(repeating: \"a\", count: \(2 * n))"))
        }

        @Test
        func `a set and a dictionary key are made from distinct numbers`() throws {
            let growth = Dictionary(uniqueKeysWithValues: Self.plan.growth.map { ($0.declaration, $0) })
            let names = Dictionary(uniqueKeysWithValues: Self.plan.values.map { ($0.name, $0.expression) })
            let tally = try #require(growth["Kit.Shelf.tally(_:)"])
            let set = try #require(tally.large.uses.compactMap { names[$0] }.last)
            #expect(set == "Swift.Set((0..<\(2 * Rule.Counted.Growth.size)).map { Swift.Int(truncatingIfNeeded: $0) })")
            let index = try #require(growth["Kit.Shelf.index(_:)"])
            let dictionary = index.small.uses.compactMap { names[$0] }
            #expect(dictionary.contains { $0.hasPrefix("Swift.Dictionary(uniqueKeysWithValues: (0..<\(Rule.Counted.Growth.size)).map { (Swift.String($0), Self.") })
        }

        @Test
        func `a call whose parameter has no sized value is listed with its reason`() {
            let unsized = Dictionary(uniqueKeysWithValues: Self.plan.unsized.map { ($0.declaration, $0.reason) })
            #expect(unsized["Kit.Shelf.unique(_:)"]?.contains("distinct elements") == true)
            #expect(unsized["Kit.Shelf.bytes(_:)"]?.contains("distinct elements") == true)
            let measured = Swift.Set(Self.plan.growth.map(\.declaration))
            #expect(!measured.contains("Kit.Shelf.unique(_:)"))
            #expect(!measured.contains("Kit.Shelf.bytes(_:)"))
        }

        @Test
        func `a call with no collection or string parameter has no growth`() {
            let measured = Swift.Set(Self.plan.growth.map(\.declaration))
            let unsized = Swift.Set(Self.plan.unsized.map(\.declaration))
            #expect(!measured.contains("Kit.Shelf.flag(_:)"))
            #expect(!unsized.contains("Kit.Shelf.flag(_:)"))
            #expect(!measured.contains("Kit.Shelf.defaulted(_:)"))
        }

        @Test
        func `a literal initialiser has no growth call, since it may trap on input no literal spells`() {
            let measured = Swift.Set(Self.plan.growth.map(\.declaration))
            let unsized = Swift.Set(Self.plan.unsized.map(\.declaration))
            #expect(!measured.contains("Kit.Path.init(stringLiteral:)"))
            #expect(!measured.contains("Kit.Path.init(arrayLiteral:)"))
            #expect(!unsized.contains("Kit.Path.init(stringLiteral:)"))
        }

        @Test
        func `the suite measures calls and bytes of each call at both sizes and prints them`() {
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: Self.plan)
            #expect(suite.text.contains("func `Kit.Shelf.init(_:) grows with its input`() {"))
            #expect(suite.text.contains("Self.grown(\"Kit.Shelf.init(_:) grows with its input\", size: \(Rule.Counted.Growth.size), small: small, large: large)"))
            #expect(suite.text.contains("static func grown(_ call: Swift.String, size: Swift.Int, small: Amounts, large: Amounts)"))
        }

        @Test
        func `a growth call the compiler refuses is removed with the values it uses`() throws {
            let plan = Self.plan
            let shelf = try #require(plan.growth.first { $0.declaration == "Kit.Shelf.init(_:)" })
            let kept = plan.removing(values: [], calls: [shelf.test])
            #expect(!kept.growth.contains { $0.test == shelf.test })
            #expect(kept.growth.contains { $0.declaration == "Kit.Shelf.count(of:)" })
        }

        @Test
        func `a grown line is read as the counts at both sizes`() {
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: Self.plan)
            let output = "grown\tKit.Shelf.init(_:) grows with its input\t1024\t5\t9\t80\t144\tKit\n"
            let outcome = Rule.Counted.Outcome.run(output, file: File.Path.Component(unchecked: "Kit Allocations Tests.swift"), suite: suite)
            #expect(
                outcome.grown["Kit.Shelf.init(_:) grows with its input"]
                    == .init(size: 1024, small: .init(calls: 5, bytes: 80), large: .init(calls: 9, bytes: 144))
            )
            #expect(outcome.counted.isEmpty)
        }

        @Test
        func `a sized collection of a nested type spells its element as a value of it is spelled`() {
            let source = """
                public struct Box {
                    public struct Edge {
                        public init() {}
                    }
                    public init(edges: [Edge]) {}
                    public init(named: [String: Edge]) {}
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            let types = plan.values.filter { $0.expression.hasPrefix("Swift.") }.map(\.type)
            #expect(Swift.Set(types) == ["Array<Box.Edge>", "Dictionary<String, Box.Edge>"], "\(types)")
        }
    }
#endif
