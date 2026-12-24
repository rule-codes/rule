#if Command
    import Rule
    import Rule_Counted
    import Testing

    @Suite
    struct `Rule.Counted+values Tests` {
        static func plan(_ source: Swift.String, knowing more: Rule.Counted.Types = .init()) -> Rule.Counted.Plan {
            var types = Rule.Counted.types(in: source)
            types.merge(more)
            return Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
        }

        static func expression(_ plan: Rule.Counted.Plan, _ declaration: Swift.String) -> Swift.String? {
            plan.calls.first { $0.declaration == declaration }?.expression
        }

        @Test
        func `a member typealias of a UTF-8 view is given one, also where the function takes it inout`() {
            let source = """
                public enum Grammar {
                    public struct Line: Sendable {
                        public init() {}
                    }
                }
                public protocol Parsing {
                    associatedtype Input
                }
                extension Grammar.Line: Parsing {
                    public typealias Input = Substring.UTF8View
                    public func parse(_ input: inout Input) -> Int { 0 }
                }
                """
            let plan = Self.plan(source)
            #expect(plan.refusals.isEmpty)
            #expect(Self.expression(plan, "Grammar.Line.parse(_:)")?.hasSuffix(".parse(&argument1)") == true)
            #expect(plan.values.contains { $0.expression == "Swift.Substring(\"a\").utf8" })
        }

        @Test
        func `a literal type of a generic float is the standard type's own`() {
            let source = """
                public struct Scale<Scalar: BinaryFloatingPoint>: Sendable {
                    public init() {}
                    public func whole(_ value: Scalar.IntegerLiteralType) -> Int { 0 }
                    public func part(_ value: Scalar.FloatLiteralType) -> Int { 0 }
                }
                """
            let plan = Self.plan(source)
            #expect(plan.refusals.isEmpty)
        }

        @Test
        func `an async declaration is called with await, as a hand-written call counts it`() {
            let source = """
                public struct Box: Sendable {
                    public init() {}
                    public func load() async -> Int { 0 }
                    public func fetch() async throws -> Int { 0 }
                    public var ready: Bool { get async { true } }
                    public static func make() async -> Int { 0 }
                }
                """
            let plan = Self.plan(source)
            #expect(plan.refusals.isEmpty)
            #expect(Self.expression(plan, "Box.load()")?.hasPrefix("await Self.") == true)
            #expect(Self.expression(plan, "Box.fetch()")?.hasPrefix("try? await Self.") == true)
            #expect(Self.expression(plan, "Box.ready")?.hasPrefix("await Self.") == true)
            #expect(Self.expression(plan, "Box.make()") == "await Box.make()")
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: plan)
            #expect(suite.text.contains("{ Benchmark.consume(await Box.make()) }"))
        }

        @Test
        func `an async initialiser makes no value, since a value is made outside an async context`() {
            let source = """
                public struct Box: Sendable {
                    public init() async {}
                    public var size: Int { 0 }
                }
                """
            let plan = Self.plan(source)
            #expect(Self.expression(plan, "Box.init()") == "await Box()")
            #expect(plan.refusals.map(\.declaration) == ["Box.size"])
        }

        @Test
        func `a type that takes a literal is given one`() {
            let source = """
                public struct Code: ExpressibleByIntegerLiteral, Sendable {
                    public init(integerLiteral value: IntegerLiteralType) {}
                    public var next: Int { 0 }
                }
                public struct Name: Sendable {
                    public var count: Int { 0 }
                }
                extension Name: ExpressibleByStringLiteral {
                    public init(stringLiteral value: StringLiteralType) {}
                }
                public func show(_ code: Code, _ name: Name) -> Int { 0 }
                """
            let plan = Self.plan(source)
            #expect(plan.values.contains { $0.type == "Code" && $0.expression == "1" })
            #expect(plan.values.contains { $0.type == "Name" && $0.expression == "\"a\"" })
            #expect(Self.expression(plan, "show(_:_:)") != nil)
            #expect(Self.expression(plan, "Name.count") != nil)
        }

        @Test
        func `a static function of the type makes its value when nothing else does`() {
            let source = """
                public struct Box: Sendable {
                    public static func make(size: Int) -> Box { fatalError() }
                    public var size: Int { 0 }
                }
                """
            let plan = Self.plan(source)
            #expect(plan.values.contains { $0.type == "Box" && $0.expression.hasPrefix("Box.make(size: Self.") })
            #expect(Self.expression(plan, "Box.size") != nil)
        }

        @Test
        func `a value stated by hand once is taken by every declaration of its type`() {
            let source = """
                public struct Box: Sendable {
                    public var size: Int { 0 }
                    public func fits(_ other: Box) -> Bool { true }
                }
                """
            let stated = Rule.Counted.values(
                in: """
                    #if (os(macOS) || os(Linux)) && !DEBUG
                        import Kit

                        extension Allocations {
                            static let box: Kit.Box = .stated
                        }
                    #endif
                    """
            )
            #expect(stated == ["Kit.Box": ".stated"])
            let plan = Self.plan(source, knowing: .init(values: stated))
            #expect(plan.refusals.isEmpty)
            #expect(plan.values.filter { $0.expression == ".stated" }.count == 1)
            #expect(Self.expression(plan, "Box.fits(_:)") != nil)
        }

        @Test
        func `a type of another module is made from that module's declarations, and the module is imported`() {
            let source = """
                public struct Box: Sendable {
                    public func fill(_ shelf: Shelf) -> Int { 0 }
                }
                extension Box {
                    public init() {}
                }
                """
            let other = Rule.Counted.Types.known(
                in: """
                    public struct Shelf: Sendable {
                        public init(depth: Int) {}
                    }
                    """,
                module: "Kit_Shelf"
            )
            #expect(Self.plan(source).refusals.map(\.declaration) == ["Box.fill(_:)"])
            let plan = Self.plan(source, knowing: other)
            #expect(plan.refusals.isEmpty)
            #expect(plan.values.contains { $0.type == "Shelf" && $0.expression.hasPrefix("Shelf(depth: Self.") })
            #expect(plan.imports == ["Kit_Shelf"])
            #expect(!plan.calls.contains { $0.declaration.hasPrefix("Shelf") })
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], guarded: plan.imports, plan: plan)
            #expect(suite.text.contains("#if canImport(Kit_Shelf)"))
        }

        @Test
        func `a protocol from a lower module is met by that module's conforming type`() {
            let source = """
                import Lower

                public func render<T: Drawable>(_ shape: T) -> Int { 0 }
                """
            let lower = Rule.Counted.Types.known(
                in: """
                    public protocol Drawable {}
                    public struct Square: Drawable, Sendable {
                        public init() {}
                    }
                    """,
                module: "Lower"
            )
            #expect(Self.plan(source).refusals.first?.reason.hasPrefix("no known type conforms") == true)
            let plan = Self.plan(source, knowing: lower)
            #expect(plan.refusals.isEmpty)
            #expect(Self.expression(plan, "render(_:)") == "(render(Self.value1) as Swift.Int)")
            #expect(plan.values.first?.type == "Square")
        }
    }
#endif
