#if Command
    #if os(Linux)
        import Compiler
        import Compiler_Symbol_Graph
        import Rule
        import Rule_Required
        import Testing

        @testable import Rule_Command

        @Suite struct `Rule.Application.Test.Required Tests` {
            static let manifest = """
                import PackageDescription
                let package = Package(
                    name: "kit",
                    products: [.library(name: "Kit", targets: ["Kit"])],
                    targets: [.target(name: "Kit"), .testTarget(name: "Kit Tests")]
                )
                """

            static func report(
                _ name: Swift.String,
                sources: [Swift.String: Swift.String],
                tests: [Swift.String: Swift.String],
                isProduct: Swift.Bool = false
            ) async throws -> Rule.Required.Report {
                let parent = "\(try Rule.Application.Test.Required.here(json: false).root)/.build/required tests"
                let root = "\(parent)/\(name)"
                Rule.Application.Sweep.remove(root)
                for directory in ["Sources/Kit", "Tests/Kit Tests", ".build/out", "graph"] { try Rule.Application.Compose.make("\(root)/\(directory)") }
                try Rule.Application.Compose.write(manifest, at: "\(root)/Package.swift")
                let library = sources.map { (file: "\(root)/Sources/Kit/\($0.key).swift", text: $0.value) }
                let suites = tests.map { (file: "\(root)/Tests/Kit Tests/\($0.key).swift", text: $0.value) }
                for (file, text) in library + suites { try Rule.Application.Compose.write(text, at: file) }
                let shared = ["swiftc", "-parse-as-library", "-index-store-path", "\(root)/.build/out", "-I", root]
                let steps = [
                    shared + [
                        "-package-name", "kit", "-module-name", "Kit", "-emit-module", "-emit-module-path", "\(root)/Kit.swiftmodule", "-emit-library", "-o",
                        "\(root)/libKit.so", "-emit-symbol-graph", "-emit-symbol-graph-dir", "\(root)/graph", "-symbol-graph-minimum-access-level", "package",
                    ] + library.map(\.file),
                    shared + ["-module-name", "Kit_Tests", "-emit-library", "-o", "\(root)/Tests.so"] + suites.map(\.file),
                ]
                for step in steps {
                    let output = try await Rule.Application.Sweep.Lint.run(step)
                    try #require(output.code == 0, "\(output.err)")
                }
                let graphs = try Rule.Application.Unused.graphs(in: "\(root)/graph")
                return try await Rule.Application.Test.Required(root: root, json: false).compared(graphs, isProduct: isProduct)
            }

            static func lines(_ report: Rule.Required.Report) -> Swift.Set<Swift.String> {
                Swift.Set(
                    report.obligations.map { obligation in
                        let state =
                            switch obligation.state {
                            case .met(let test): "met by \(test.name)"
                            case .elsewhere(let test): "elsewhere in \(test.file)"
                            case .unmet: "unmet"
                            }
                        return "\(obligation.declaration), \(obligation.kind.spelled): \(state)"
                    }
                )
            }

            @Test(.timeLimit(.minutes(1))) func `members of a generic type, overloads and a hand-written witness are each matched by what a test refers to`() async throws {
                let report = try await Self.report(
                    "generic",
                    sources: [
                        "Box": """
                        public struct Box<Value> {
                            public let value: Value
                            public init(value: Value) { self.value = value }
                            public func map<New>(_ change: (Value) -> New) -> Box<New> { Box<New>(value: change(value)) }
                            public func add(_ other: Int) -> Int { other }
                            public func add(_ other: String) -> String { other }
                            public func _hidden() -> Int { 1 }
                            package func inner() -> Int { 1 }
                        }
                        extension Box: Equatable where Value: Equatable {
                            public static func == (left: Self, right: Self) -> Bool { left.value == right.value }
                        }
                        extension Box: Hashable where Value: Hashable {
                            public func hash(into hasher: inout Hasher) { hasher.combine(value) }
                        }
                        extension Box: Comparable where Value: Comparable {
                            public static func < (left: Self, right: Self) -> Bool { left.value < right.value }
                        }
                        extension Box: ExpressibleByIntegerLiteral where Value == Int {
                            public init(integerLiteral value: Int) { self.init(value: value) }
                        }
                        """,
                        "Box+Text": """
                        extension Box { public var text: String { "\\(value)" } }
                        extension Box where Value == Int { public func only() -> Int { value } }
                        extension Box where Value == String { public func only() -> Int { 0 } }
                        """,
                    ],
                    tests: [
                        "Box Tests": """
                        import Kit
                        import Testing

                        enum Laws {
                            static func violation<Value: Hashable>(groups: [[Value]]) -> String? { nil }
                        }

                        @Suite struct `Box Tests` {
                            func made() -> Box<Int> { Box(value: 1).map { $0 + 1 } }
                            @Test func `maps`() { #expect(made().value == 2) }
                            @Test func `adds`() { #expect(Box(value: 1).add(2) == 2) }
                            @Test func `laws`() { #expect(Laws.violation(groups: [[Box(value: 1)]]) == nil) }
                            @Test func `literal`() { let box: Box<Int> = 5; #expect(box.value == 5) }
                            @Test func `text`() { #expect(Box(value: 1).text == "1") }
                            @Test func `apart`() { #expect(1 + 1 == 2) }
                            @Test func `silent`() { _ = Box(value: 1).add("a") }
                        }
                        """
                    ]
                )
                #expect(
                    Self.lines(report) == [
                        "Box.map(_:), example: met by maps", "Box.add(_:), example: met by adds", "Box.add(_:), example: unmet",
                        "Box: Swift.Equatable, law: met by laws", "Box: Swift.Hashable, law: met by laws", "Box: Swift.Comparable, law: unmet",
                        "Box.init(integerLiteral:), example: met by literal",
                        "Box.text, example: elsewhere in Tests/Kit Tests/Box Tests.swift",
                        "Box.only() where Value == Int, example: unmet", "Box.only() where Value == String, example: unmet",
                    ]
                )
                #expect(report.strays.map(\.test.name) == ["apart"])
                #expect(report.obligations.first { $0.declaration == "Box.text" }?.place == "Tests/Kit Tests/Box+Text Tests.swift")
                #expect(report.declarations == (owed: 10, met: 5, elsewhere: 1, unmet: 4))
            }

            @Test(.timeLimit(.minutes(1))) func `a protocol owes a law for each requirement and an example for each default`() async throws {
                let report = try await Self.report(
                    "protocol",
                    sources: [
                        "Shape": """
                        public protocol Shape {
                            associatedtype Unit
                            var area: Int { get }
                            func grown(by factor: Int) -> Self
                        }
                        extension Shape { public var twice: Int { area * 2 } }
                        """,
                        "Square": """
                        public struct Square: Shape {
                            public typealias Unit = Int
                            public let side: Int
                            public init(side: Int) { self.side = side }
                            public var area: Int { side * side }
                            public func grown(by factor: Int) -> Self { Self(side: side * factor) }
                        }
                        """,
                    ],
                    tests: [
                        "Shape Tests": """
                        import Kit
                        import Testing

                        enum Laws {
                            static func violation<Value: Shape>(_ shape: Value) -> String? { shape.area < 0 ? "area" : nil }
                        }

                        @Suite struct `Shape Tests` {
                            @Test func `doubles`() { #expect(Square(side: 2).twice == 8) }
                        }
                        """,
                        "Square Tests": """
                        import Kit
                        import Testing

                        @Suite struct `Square Tests` {
                            @Test func `laws`() { #expect(Laws.violation(Square(side: 2)) == nil) }
                        }
                        """,
                        "Other Tests": """
                        import Kit
                        import Testing

                        @Suite struct `Other Tests` {
                            @Test func `area`() { #expect(Square(side: 2).area == 4) }
                        }
                        """,
                    ]
                )
                #expect(
                    Self.lines(report) == [
                        "Shape.area, law: met by laws", "Shape.grown(by:), law: unmet",
                        "Shape.twice, example: met by doubles", "Square: Shape, law: met by laws",
                    ]
                )
                #expect(report.strays.map(\.test.name) == ["area"])
                #expect(report.strays.map(\.source) == [nil])
            }

            @Test(.timeLimit(.minutes(1))) func `refusals, constants, cases and setters each owe their own kind`() async throws {
                let sources = [
                    "Unit": """
                    public enum Unit: String { case metre, foot }
                    public enum Level: Comparable { case low, high }
                    public enum Plain { case one }
                    public struct Name: Hashable { let text: String }
                    extension Name {
                        public func hash(into hasher: inout Hasher) { hasher.combine(text) }
                        public static func == (left: Name, right: String) -> Bool { left.text == right }
                    }
                    """,
                    "Reading": """
                    public protocol __Key { static var testValue: Self { get } }
                    public struct Reading: __Key {
                        public enum Error: Swift.Error { case empty, long }
                        public static let zero = Self(raw: 0)
                        public static let testValue = Self(raw: 0)
                        public static let one = Self(raw: 1)
                        public var raw: Int
                        public init(raw: Int) { self.raw = raw }
                        public init?(positive value: Int) { guard value > 0 else { return nil }; raw = value }
                        public init(text: String) throws(Error) {
                            guard !text.isEmpty else { throw .empty }
                            guard text.count < 3 else { throw .long }
                            raw = text.count
                        }
                        public var half: Int { get { raw / 2 } set { raw = newValue * 2 } }
                        public subscript(_ index: Int) -> Int { raw + index }
                    }
                    @resultBuilder public enum List { public static func buildBlock(_ parts: Int...) -> [Int] { parts } }
                    public func list(@List _ make: () -> [Int]) -> [Int] { make() }
                    """,
                ]
                let report = try await Self.report(
                    "kinds",
                    sources: sources,
                    tests: [
                        "Unit Tests": """
                        import Kit
                        import Testing

                        @Suite struct `Unit Tests` {
                            @Test func `cases`() { #expect([Unit.metre, .foot].map(\\.rawValue) == ["metre", "foot"]) }
                            @Test func `low`() { #expect(Level.low == Level.low) }
                        }
                        """,
                        "Reading Tests": """
                        import Kit
                        import Testing

                        @Suite struct `Reading Tests` {
                            @Test func `constants`() { #expect([Reading.zero, .one].map(\\.raw) == [0, 1]) }
                            @Test func `positive`() { #expect(Reading(positive: 2)?.raw == 2) }
                            @Test func `empty`() { #expect(throws: Reading.Error.empty) { try Reading(text: "") } }
                            @Test func `long`() { #expect(Reading.Error.long == Reading.Error.long) }
                            @Test func `half`() { #expect(Reading(raw: 4).half == 2) }
                            @Test func `index`() { #expect(Reading(raw: 4)[1] == 5) }
                            @Test func `builds`() { #expect(list { 1; 2 } == [1, 2]) }
                        }
                        """,
                    ]
                )
                #expect(
                    Self.lines(report) == [
                        "Name: Swift.Hashable, law: unmet", "Name.==(_:_:), example: unmet", "Unit, snapshot: met by cases", "Level, snapshot: unmet",
                        "Reading: zero, one, snapshot: met by constants",
                        "Reading.init(positive:), example: met by positive", "Reading.init(positive:), refusal: unmet",
                        "Reading.init(text:), example: met by empty",
                        "Reading.Error.empty, refusal: met by empty", "Reading.Error.long, refusal: unmet",
                        "Reading.half, example: unmet", "Reading.subscript(_:), example: met by index",
                        "List.buildBlock(_:), example: met by builds", "list(_:), example: met by builds",
                    ]
                )
            }

            @Test(.timeLimit(.minutes(1))) func `a view owes a snapshot of its whole text, and in a product nothing, while package declarations count there`() async throws {
                let sources = [
                    "Page": """
                    public protocol View { func render() -> String }
                    public enum SQL { public struct Select { public init() {}; public let text = "SELECT" } }
                    public func newest(_ id: Int) -> SQL.Select { SQL.Select() }
                    public struct Page: View {
                        public init() {}
                        public func render() -> String { "<p></p>" }
                    }
                    public struct Row<Content: View>: View {
                        let content: Content
                        public func render() -> String { content.render() }
                    }
                    public func row<Content: View>(_ content: () -> Content) -> Row<Content> where Content: Equatable { Row(content: content()) }
                    package func price(_ cards: Int) -> Int { cards * 2 }
                    """
                ]
                let tests = [
                    "Page Tests": """
                    import Kit
                    import Testing

                    @Suite struct `Page Tests` {
                        @Test(.timeLimit(.minutes(1))) func `part`() { #expect(Page().render().contains("p")) }
                        @Test(.timeLimit(.minutes(1))) func `whole`() { #expect(Page().render() == "<p></p>") }
                    }
                    """
                ]
                let library = try await Self.report("view", sources: sources, tests: tests)
                #expect(
                    Self.lines(library) == [
                        "View.render(), example: met by part", "Page: View, snapshot: met by whole", "Row: View, snapshot: unmet", "row(_:), snapshot: unmet",
                        "newest(_:), snapshot: unmet",
                    ]
                )
                let product = try await Self.report("product", sources: sources, tests: tests, isProduct: true)
                #expect(Self.lines(product) == ["View.render(), example: met by part", "price(_:), example: unmet"])
            }

            @Test
            func `the graphs of a count are those of every Swift target that is no test`() throws {
                let described = """
                    {"targets": [
                        {"type": "library", "module_type": "SwiftTarget", "c99name": "Kit_Test_Support"},
                        {"type": "test", "module_type": "SwiftTarget", "c99name": "Kit_Tests"},
                        {"type": "library", "module_type": "ClangTarget", "c99name": "CKit"},
                        {"type": "executable", "module_type": "SwiftTarget", "c99name": "Kit"}
                    ]}
                    """
                #expect(try Rule.Application.Test.Required.modules(described: described) == ["Kit", "Kit_Test_Support"])
            }
        }
    #endif
#endif
