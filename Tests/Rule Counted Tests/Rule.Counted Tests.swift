#if Command
    import File_System
    import Git
    import Package
    import Rule
    import Rule_Counted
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
        func `a value generic takes the number an extension states`() {
            let source = """
                public struct Grid<let Rows: Int, let Columns: Int> {
                    public init() {}
                }

                extension Grid where Rows == 3, Columns == 3 {
                    public static var square: Int { 0 }
                }

                extension Grid where Rows == Columns, Columns == 4 {
                    public static var large: Int { 0 }
                }

                extension Grid {
                    public static var any: Int { 0 }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            let expressions = plan.calls.map(\.expression)
            #expect(expressions.contains("Grid<3, 3>.square"))
            #expect(expressions.contains("Grid<4, 4>.large"))
            #expect(expressions.contains("Grid<2, 2>.any"))
        }

        @Test
        func `a nested type keeps what the extension around it states`() {
            let source = """
                public struct Grid<let Rows: Int> {}

                extension Grid where Rows == 4 {
                    public struct Rigid {
                        public init() {}
                    }
                }

                extension Grid.Rigid {
                    public static var still: Int { 0 }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            #expect(plan.calls.map(\.expression).contains("Grid<4>.Rigid.still"))
        }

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
            #expect(spelled.contains("Kit.Mode.slow(_:)"))
        }

        @Test
        func `a declaration only Embedded Swift builds is not read`() {
            let source = """
                public struct Kit<Value> {
                    #if !hasFeature(Embedded)
                        public init(value: Value, flag: Bool) {}
                    #else
                        public init(value: Value) {}
                    #endif
                    #if hasFeature(Embedded)
                        public var embedded: Int { 0 }
                    #elseif os(Linux)
                        public var linux: Int { 0 }
                    #endif
                }
                """
            let spelled = Rule.Counted.declarations(in: source).map(\.spelled)
            #expect(spelled.contains("Kit.init(value:flag:)"))
            #expect(!spelled.contains("Kit.init(value:)"))
            #expect(!spelled.contains("Kit.embedded"))
            #expect(spelled.contains("Kit.linux"))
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
            #expect(refused["Kit.Box.grow()"] == nil)
            #expect(calls["Kit.Box.grow()"]?.expression == "copy.grow()")
            #expect(calls["Kit.Box.parse()"]?.expression.hasPrefix("try? Self.") == true)
            #expect(calls["Kit.Box.map(_:)"]?.expression.hasSuffix(".map(Self.value1) as Swift.Int)") == true)
            #expect(calls["Kit.Box.run(_:)"]?.expression.hasSuffix(".run({ })") == true)
        }

        @Test
        func `a suite is guarded by !DEBUG, counts with the counter, and names its struct after @Suite`() {
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: Self.source))
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: plan)
            let first = suite.text.split(separator: "\n").first.map(Swift.String.init) ?? ""
            #expect(first.hasPrefix("#if") && first.contains("!DEBUG"))
            #expect(suite.text.contains("Allocation.Count.measure"))
            #expect(suite.text.contains("@Suite(.serialized)\n    struct Allocations {"))
            #expect(suite.text.contains("Self.record(\"top(_:) makes no allocation\", expected: 0) { Benchmark.consume(top(Self."))
            #expect(suite.text.contains("Self.record(\"Kit.Box.name(prefix:) makes at most one allocation\", expected: 1)"))
            #expect(suite.text.contains("static func record(_ call: Swift.String, expected: Swift.UInt, _ body: () -> Swift.Void) {"))
        }

        @Test
        func `a suite throws once before any counted call`() {
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: Rule.Counted.plan([]))
            #expect(suite.text.contains("_ = Self.firstThrow\n            let watch"))
        }

        @Test
        func `an initializer of a class expects one allocation, in its body or in an extension`() {
            let source = """
                public final class Box {
                    public init() {}
                }
                extension Box {
                    public convenience init(a: Int) { self.init() }
                }
                public struct Value {
                    public init() {}
                }
                extension Value {
                    public init(a: Int) {}
                }
                """
            var types = Rule.Counted.types(in: source)
            types.declarations = []
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            let expected = Dictionary(uniqueKeysWithValues: plan.calls.map { ($0.declaration, $0.expected) })
            #expect(expected["Box.init()"] == 1)
            #expect(expected["Box.init(a:)"] == 1)
            #expect(expected["Value.init()"] == 0)
            #expect(expected["Value.init(a:)"] == 0)
        }

        @Test
        func `a value type's initializer and a property expect what the made value itself allocates`() {
            let source = """
                extension [UInt8] {
                    public init(zeros: Int) { self.init(repeating: 0, count: zeros) }
                }
                extension String {
                    public init(stars: Int) { self.init(repeating: "*", count: stars) }
                }
                public struct Value {
                    public init() {}
                    public var customMirror: Swift.Mirror { Swift.Mirror(self, children: [:]) }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source))
            let expected = Dictionary(uniqueKeysWithValues: plan.calls.map { ($0.declaration, $0.expected) })
            #expect(expected["[UInt8].init(zeros:)"] == 1)
            #expect(expected["String.init(stars:)"] == 1)
            #expect(expected["Value.init()"] == 0)
            #expect(expected["Value.customMirror"] == 3)
            #expect(plan.calls.contains { $0.test == "Value.customMirror makes at most 3 allocations" })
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
            let outcome = Rule.Counted.Outcome.build(output, file: File.Path.Component(unchecked: "Kit Allocations Tests.swift"), suite: suite)
            #expect(outcome.failed == [box.name])
            #expect(!outcome.elsewhere)
            let kept = plan.removing(values: outcome.failed, calls: [])
            #expect(!kept.calls.contains { $0.declaration == "Kit.Box.doubled" })
            #expect(kept.calls.contains { $0.declaration == "top(_:)" })
            #expect(!kept.values.contains { $0.name == box.name })
        }

        @Test
        func `a value that throws while it is built is named by the line of its try`() {
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: Self.source))
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: plan)
            guard let box = plan.values.first(where: { $0.type == "Kit.Box" }) else {
                Issue.record("\(plan.values.map(\.type))")
                return
            }
            let line = suite.owners.first { $0.value == box.name }?.key ?? 0
            let output = "Kit_Allocations/Kit Allocations.swift:\(line): Fatal error: 'try!' expression unexpectedly raised an error: Kit.Failure()\n"
            let outcome = Rule.Counted.Outcome.run(output, file: File.Path.Component(unchecked: "Kit Allocations.swift"), suite: suite)
            #expect(outcome.trapped == box.name)
        }

        @Test
        func `a record name built by interpolation is left to the count the run prints`() {
            let text = #"""
                Self.record("Kit.\(name).encode(to:)", expected: 1) {}
                Self.record("Kit.Box.doubled", expected: 0) {}
                """#
            #expect(Rule.Counted.recorded(in: text) == ["Kit.Box.doubled"])
        }

        @Test
        func `each call's printed count is read, and a run that stopped names its call`() {
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: Self.source))
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: plan)
            let name = plan.calls.first { $0.declaration == "Kit.Box.name(prefix:)" }?.test ?? ""
            let top = plan.calls.first { $0.declaration == "top(_:)" }?.test ?? ""
            #expect(suite.text.contains("Swift.print(\"counted\\t\\(call)\\t\\(count)\\t\\(expected)\\tKit\")"))
            let output = """
                ◇ Test "\(name)" started.
                counted\t\(name)\t3\t1\tKit
                counted\tKit.Box.map(_:)\t0\t0\tKit
                counted\tOther.call()\t5\t0\tOther
                ✘ Test "\(name)" failed after 0.001 seconds with 1 issue.
                ◇ Test "\(top)" started.
                """
            let outcome = Rule.Counted.Outcome.run(output, file: File.Path.Component(unchecked: "Kit Allocations.swift"), suite: suite)
            #expect(outcome.counted[name] == 3)
            #expect(outcome.counted["Kit.Box.map(_:)"] == 0)
            #expect(outcome.counted["Other.call()"] == nil)
            #expect(outcome.crashed == top)
        }

        @Test
        func `a call that does not return within the limit ends the run, and its timed-out line names it`() {
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: Self.source))
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: plan, limit: 5)
            #expect(suite.text.contains("static let secondsPerCall = 5"))
            #expect(suite.text.contains("let watch = DispatchWorkItem { Self.timedOut(call) }"))
            #expect(suite.text.contains("Swift.print(\"timedout\\t\\(call)\\t\\(Self.secondsPerCall)\\tKit\")"))
            #expect(suite.text.contains("_exit(1)"))
            let name = plan.calls.first { $0.declaration == "Kit.Box.name(prefix:)" }?.test ?? ""
            let output = """
                ◇ Test "\(name)" started.
                timedout\t\(name)\t5\tKit
                timedout\tOther.call()\t5\tOther
                """
            let outcome = Rule.Counted.Outcome.run(output, file: File.Path.Component(unchecked: "Kit Allocations.swift"), suite: suite)
            #expect(outcome.timedOut == [name])
            #expect(outcome.counted[name] == nil)
            #expect(Rule.Counted.Refusal.Cause(reason: Rule.Counted.Refusal.timedOut) == .hand)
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

        @Test
        func `a library in the Test Support role is not counted`() {
            let manifest = """
                let package = Package(
                    name: "kit",
                    products: [
                        .library(name: "Kit", targets: ["Kit"]),
                        .library(name: "Kit Test Support", targets: ["Kit Test Support"]),
                    ],
                    targets: [
                        .target(name: "Kit"),
                        .target(name: "Kit Test Support", path: "Tests/Kit Test Support"),
                    ]
                )
                """
            #expect(Rule.Counted.Manifest(manifest).libraries.map(\.target) == ["Kit"])
        }

        static let generic = """
            public enum Either<Left, Right> {
                case left(Left)
                case right(Right)
            }

            extension Either {
                public var isLeft: Bool { true }
                public func swapped() -> Either<Right, Left> { fatalError() }
            }

            extension Either where Left: BinaryInteger {
                public func sum() -> Left { 0 }
            }

            extension Collection where Element == UInt8 {
                public func checksum() -> UInt8 { 0 }
            }

            extension Swift.Array {
                public enum Builder {
                    public static func buildBlock() -> [Element] { [] }
                }
            }

            public struct Transform<Source, Failure: Swift::Error> {
                public init(_ body: @escaping (consuming Source) throws(Failure) -> Source) {}
                public func apply(_ source: consuming Source) throws(Failure) -> Source { source }
            }

            public func first<C: Collection>(of collection: C) -> C.Element? { nil }

            public func pick<T: StringProtocol, U>(_ text: T, or other: U) -> U where U: FloatingPoint { other }

            public func shaped<T: Kit.Shape>(_ value: T) -> Int { 0 }
            """

        @Test
        func `a generic parameter gets a standard type that meets its requirements`() {
            let source = Self.generic
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), shapes: Rule.Counted.shapes(in: source))
            let calls = Dictionary(uniqueKeysWithValues: plan.calls.map { ($0.declaration, $0.expression) })
            let values = Dictionary(uniqueKeysWithValues: plan.values.map { ($0.name, $0) })
            let refused = Dictionary(uniqueKeysWithValues: plan.refusals.map { ($0.declaration, $0.reason) })
            let receiver = plan.calls.first { $0.declaration == "Either.isLeft" }?.uses.first.flatMap { values[$0] }
            #expect(receiver?.type == "Either<Int, Int>")
            #expect(receiver?.expression.hasPrefix("Either<Int, Int>.left(Self.") == true)
            #expect(calls["Either.sum()"] != nil)
            #expect(calls["Collection.checksum()"]?.hasSuffix(".checksum()") == true)
            let bytes = plan.calls.first { $0.declaration == "Collection.checksum()" }?.uses.first.flatMap { values[$0] }
            #expect(bytes?.type == "Array<UInt8>")
            #expect(calls["Swift.Array.Builder.buildBlock()"] == "Swift.Array<Int>.Builder.buildBlock()")
            #expect(plan.calls.first { $0.declaration == "Swift.Array.Builder.buildBlock()" }?.expected == 1)
            #expect(calls["Transform.init(_:)"] == "Transform<Int, CancellationError>({ _ in Self.value1 })")
            #expect(calls["first(of:)"]?.hasPrefix("(first(of: Self.") == true)
            #expect(calls["first(of:)"]?.hasSuffix(" as Swift.Int?)") == true)
            #expect(calls["pick(_:or:)"]?.hasPrefix("(pick(Self.") == true)
            #expect(calls["pick(_:or:)"]?.hasSuffix(" as Swift.Double)") == true)
            #expect(refused["shaped(_:)"] == "no known type conforms to Kit.Shape")
        }

        @Test
        func `a generic result named inside its owner is written with its owner`() {
            let source = """
                public enum Kit {
                    public typealias Value<Scalar> = Tagged<Kit, Scalar>
                    public struct Item { public init() {} }
                    public static func value<Scalar>(_ scalar: Scalar) -> Value<Scalar> { fatalError() }
                    public static func item<Scalar>(_ scalar: Scalar) -> Item? { nil }
                    public static func whole<Scalar>(_ scalar: Scalar) -> Kit.Value<Scalar> { fatalError() }
                    public static func same<Item>(_ item: Item) -> Item { item }
                    public enum Inner {
                        public static func value<Scalar>(_ scalar: Scalar) -> [Value<Scalar>] { [] }
                    }
                }
                public struct Box<Element> {
                    public struct Index { public init() {} }
                    public static func index<Key>(_ key: Key) -> Index { Index() }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            let calls = Dictionary(uniqueKeysWithValues: plan.calls.map { ($0.declaration, $0.expression) })
            #expect(calls["Kit.value(_:)"]?.hasSuffix(" as Kit.Value<Swift.Int>)") == true)
            #expect(calls["Kit.item(_:)"]?.hasSuffix(" as Kit.Item?)") == true)
            #expect(calls["Kit.whole(_:)"]?.hasSuffix(" as Kit.Value<Swift.Int>)") == true)
            #expect(calls["Kit.same(_:)"]?.hasSuffix(" as Swift.Int)") == true)
            #expect(calls["Kit.Inner.value(_:)"]?.hasSuffix(" as [Kit.Value<Swift.Int>])") == true)
            #expect(calls["Box.index(_:)"]?.hasSuffix(" as Box<Swift.Int>.Index)") == true)
        }

        @Test
        func `a parameter typed by a typealias takes a value of the type it names`() {
            let source = """
                public struct Box<Element> {
                    public init(_ element: Element) {}
                }

                public enum Kit {
                    public typealias Name = Swift.String
                    public typealias Parcel = Box<Int>
                    public enum Space {}
                    public typealias Room = Kit.Space
                }

                extension Kit.Space {
                    public struct Point: Sendable {
                        public init() {}
                    }
                }

                extension Kit {
                    public static func name(_ name: Name) -> Int { 0 }
                    public static func parcel(_ parcel: Kit.Parcel) -> Int { 0 }
                    public static func point(_ point: Kit.Room.Point) -> Int { 0 }
                    public static func selected(_ name: Other::Name) -> Int { 0 }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            let calls = Swift.Set(plan.calls.map(\.declaration))
            #expect(calls.isSuperset(of: ["Kit.name(_:)", "Kit.parcel(_:)", "Kit.point(_:)"]))
            #expect(plan.values.contains { $0.type == "Kit.Parcel" })
            #expect(plan.refusals.map(\.reason) == ["no value for a parameter of type Other::Name"])
        }

        @Test
        func `values of the standard library's types are built from literals`() {
            let source = """
                public func take(
                    _ a: Set<Int>,
                    _ b: [String: Int],
                    _ c: Range<Int>,
                    _ d: ClosedRange<Double>,
                    _ e: Result<String, Never>,
                    _ f: Bool?,
                    _ g: Swift.Dictionary<Int, [UInt8]>,
                    _ h: Int.Type,
                    _ i: Void,
                    _ j: (Int, String),
                    _ k: (first: Bool, second: Int)
                ) -> Int { 0 }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source))
            let expressions = Dictionary(plan.values.map { ($0.type, $0.expression) }, uniquingKeysWith: { first, _ in first })
            #expect(plan.calls.map(\.declaration) == ["take(_:_:_:_:_:_:_:_:_:_:_:)"])
            #expect(expressions["(Int, String)"]?.hasPrefix("(Self.") == true)
            #expect(expressions["(first: Bool, second: Int)"]?.hasPrefix("(first: Self.") == true)
            #expect(expressions["Set<Int>"]?.hasPrefix("[Self.") == true)
            #expect(expressions["[String: Int]"]?.contains(": Self.") == true)
            #expect(expressions["Range<Int>"]?.contains("..<") == true)
            #expect(expressions["ClosedRange<Double>"]?.contains("...") == true)
            #expect(expressions["Result<String, Never>"]?.hasPrefix(".success(Self.") == true)
            #expect(expressions["Int.Type"] == "Int.self")
            #expect(expressions["Void"] == "()")
        }

        @Test
        func `a parameter that takes a function gets a closure that captures nothing`() {
            let source = """
                public enum Kit {
                    public static func keep(_ body: @escaping @Sendable (Int, String) throws -> Bool) -> Int { 0 }
                    public static func each(_ body: () -> Void) -> Int { 0 }
                    public static func maybe(_ body: ((Int) -> Int)?) -> Int { 0 }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source))
            let calls = Dictionary(uniqueKeysWithValues: plan.calls.map { ($0.declaration, $0.expression) })
            #expect(calls["Kit.keep(_:)"]?.hasPrefix("Kit.keep({ _, _ in Self.") == true)
            #expect(calls["Kit.each(_:)"] == "Kit.each({ })")
            #expect(calls["Kit.maybe(_:)"]?.hasPrefix("Kit.maybe({ _ in Self.") == true)
        }

        @Test
        func `the compiler's errors are read through its color codes`() {
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: Self.source))
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: plan)
            let line = suite.owners.first { $0.value == plan.calls.first?.test }?.key ?? 0
            let place = "\u{1B}[1m/x/Tests/Kit Allocations/Kit Allocations.swift:\(line):62: \u{1B}[0m"
            let message = "\u{1B}[0;1;31merror: \u{1B}[0m\u{1B}[1mgeneric parameter 'Element' could not be inferred\n"
            let output = place + message + "error: Build failed\n"
            let outcome = Rule.Counted.Outcome.build(output, file: File.Path.Component(unchecked: "Kit Allocations.swift"), suite: suite)
            #expect(outcome.failed == [plan.calls.first?.test ?? ""])
            #expect(outcome.messages[plan.calls.first?.test ?? ""] == "generic parameter 'Element' could not be inferred")
            #expect(
                Rule.Counted.Outcome.errors(output) == [
                    "/x/Tests/Kit Allocations/Kit Allocations.swift:\(line):62: error: generic parameter 'Element' could not be inferred"
                ]
            )
            #expect(Rule.Counted.Outcome.errors("Building for production...\nsomething went wrong\n") == ["Building for production...", "something went wrong"])
        }

        @Test
        func `a name that swift-testing has too is bound to the package's, from a file that does not import Testing`() {
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: Self.source))
            let first = Rule.Counted.Suite(module: "Kit", imports: ["Low"], plan: plan)
            let test = plan.calls.first?.test ?? ""
            let line = first.owners.first { $0.value == test }?.key ?? 0
            let output = "/x/Tests/Kit Allocations/Kit Allocations.swift:\(line):20: error: 'Test' is ambiguous for type lookup in this context\n"
            let outcome = Rule.Counted.Outcome.build(output, file: File.Path.Component(unchecked: "Kit Allocations.swift"), suite: first)
            #expect(outcome.ambiguous == ["Test"])

            let again = Rule.Counted.Suite(module: "Kit", imports: ["Low"], plan: plan, shadowed: ["Test"])
            #expect(again.text.contains("private typealias Test = Counted_Test"))
            #expect(!first.text.contains("Counted_Test"))
            let names = Rule.Counted.Suite.names(["Test"], module: "Kit", imports: ["Low", "Testing"])
            #expect(names.contains("typealias Counted_Test = Test\n"))
            #expect(Rule.Counted.Suite.names(["Test"], module: "Kit", imports: ["Test"]).contains("typealias Counted_Test = Test::Test\n"))
            #expect(names.contains("import Low") && !names.contains("import Testing"))
            #expect(Rule.Counted.Outcome.unnamed("/x/Tests/Kit Allocations/Names.swift:4:30: error: cannot find type 'Test' in scope", test: "Kit Allocations"))
            #expect(!Rule.Counted.Outcome.unnamed(output, test: "Kit Allocations"))
        }

        @Test
        func `an array conforms to a package's protocol only with an element that does`() {
            let source = """
                public protocol View {}
                extension View { public func pressed(_ on: Bool) -> Int { 1 } }
                extension Array: View where Element: View {}
                public struct Leaf: View { public init() {} }
                public struct Box<Content: View> { public init(_ content: Content) {} }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            #expect(!plan.values.contains { $0.type.contains("Int]") || $0.type.contains("Array<Int>") })
            #expect(plan.values.contains { $0.type == "Leaf" })
            #expect(plan.calls.contains { $0.declaration == "Box.init(_:)" && $0.expression.contains("Box<Leaf>") })
        }

        @Test
        func `a nested type named Type is reached through an alias, which the compiler does not read as a metatype`() {
            let source = """
                public enum Input { public enum `Type` {} }
                extension Input.`Type` { public struct Mark { public init() {}; public func size() -> Int { 1 } } }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: plan)
            #expect(suite.text.contains("private typealias Counted_Type1 = Input.`Type`\n"))
            #expect(suite.text.contains("= Counted_Type1.Mark()"))
            #expect(!suite.text.contains("= Input.`Type`.Mark()"))
        }

        @Test
        func `a type named with a module selector is one type, and a package's Error is not the protocol`() {
            let source = """
                public struct Error: Swift::Error {
                    public let code: Code
                    public init(code: Code) { self.code = code }
                }

                extension Error::Error {
                    public enum Code: Sendable {
                        case posix(Int32)
                    }
                }

                extension Error.Code {
                    public var isPosix: Bool { true }
                }

                extension Error::Error {
                    public var described: Swift::String { "" }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), shapes: Rule.Counted.shapes(in: source))
            let calls = Dictionary(uniqueKeysWithValues: plan.calls.map { ($0.declaration, $0.expression) })
            let values = Dictionary(uniqueKeysWithValues: plan.values.map { ($0.name, $0) })
            #expect(plan.refusals.isEmpty)
            #expect(calls["Error.Code.isPosix"] != nil)
            let receiver = plan.calls.first { $0.declaration == "Error::Error.described" }?.uses.first.flatMap { values[$0] }
            #expect(receiver?.expression.hasPrefix("Error::Error(code: Self.") == true)
            let code = receiver?.uses.first.flatMap { values[$0] }
            #expect(code?.expression.hasPrefix("Error::Error.Code.posix(Self.") == true)
        }

        @Test
        func `a tuple expects each new collection it returns, an optional or a Result what it holds`() {
            let source = """
                public enum Shapes {
                    public static func all() -> Result<[Int], Never> { .success([]) }
                    public static func one() -> Swift.Result<Int, Never> { .success(0) }
                    public static func split() -> (satisfying: Set<Int>, failing: Set<Int>) { ([], []) }
                    public static func named() -> (String, Int) { ("", 0) }
                    public static func some() -> [Int]? { nil }
                    public static func text() -> Optional<String> { nil }
                    public static func pair() -> (first: (Int) -> Int, second: [Int]) { ({ $0 }, []) }
                    public static func unreachable(first: Never) -> [Int] {}
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source))
            let expected = Dictionary(uniqueKeysWithValues: plan.calls.map { ($0.declaration, $0.expected) })
            #expect(expected["Shapes.all()"] == 1)
            #expect(expected["Shapes.one()"] == 0)
            #expect(expected["Shapes.split()"] == 2)
            #expect(expected["Shapes.named()"] == 1)
            #expect(expected["Shapes.some()"] == 1)
            #expect(expected["Shapes.text()"] == 1)
            #expect(expected["Shapes.pair()"] == 1)
            #expect(!Rule.Counted.declarations(in: source).map(\.spelled).contains("Shapes.unreachable(first:)"))
        }

        @Test
        func `a mutating call and an inout argument use a variable copy made before the count`() {
            let source = """
                public struct Counter: Hashable {
                    public init(start: Int) {}
                    public mutating func bump() -> Int { 0 }
                    public consuming func finish() -> Int { 0 }
                    public static func run(_ value: inout Int) -> Int { 0 }
                    public func hash(into hasher: inout Hasher) {}
                    public func withLock(_ body: (inout Int) -> Int) -> Int { 0 }
                }
                public struct Unique: ~Copyable {
                    public consuming func close() -> Int { 0 }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source))
            let calls = Dictionary(uniqueKeysWithValues: plan.calls.map { ($0.declaration, $0) })
            let refused = Dictionary(uniqueKeysWithValues: plan.refusals.map { ($0.declaration, $0.reason) })
            #expect(calls["Counter.bump()"]?.expression == "copy.bump()")
            #expect(calls["Counter.bump()"]?.setup.first?.hasPrefix("var copy = Self.value") == true)
            #expect(calls["Counter.finish()"]?.expression == "copy.finish()")
            #expect(calls["Counter.run(_:)"]?.expression == "Counter.run(&argument1)")
            #expect(calls["Counter.run(_:)"]?.setup.first?.hasPrefix("var argument1 = Self.value") == true)
            #expect(calls["Counter.hash(into:)"]?.expression.hasSuffix(".hash(into: &argument1)") == true)
            #expect(plan.values.contains { $0.type == "Hasher" && $0.expression == "Swift.Hasher()" })
            #expect(calls["Counter.withLock(_:)"]?.expression.hasSuffix(".withLock({ _ in Self.value1 })") == true)
            #expect(refused["Unique.close()"] == "consumes a noncopyable value, which a count cannot call twice")
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: plan)
            let test = calls["Counter.bump()"]?.test ?? ""
            let line = suite.text.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains("var copy = Self.value") }
            #expect(line.map { suite.owners[$0 + 1] } == test)
        }

        @Test
        func `a list in a collection may be stored too`() {
            let source = """
                public enum Shapes {
                    public static func lists() -> [String: [Int]] { [:] }
                    public static func names() -> [String: String] { [:] }
                    public static func rows() -> [[Int]] { [] }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source))
            let expected = Dictionary(uniqueKeysWithValues: plan.calls.map { ($0.declaration, $0.expected) })
            #expect(expected == ["Shapes.lists()": 2, "Shapes.names()": 1, "Shapes.rows()": 2])
        }

        @Test
        func `an array a call writes into has its own room before the count`() {
            let source = """
                public struct Writer: Hashable {
                    public init() {}
                    public func write(_ value: Int, into buffer: inout [UInt8]) {}
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source))
            let call = plan.calls.first { $0.declaration == "Writer.write(_:into:)" }
            #expect(call?.setup.count == 1)
            #expect(call?.setup.first?.hasSuffix("; argument1.reserveCapacity(4096)") == true)
        }

        @Test
        func `a nested type is no literal because a root type of its name is one`() {
            let source = """
                public struct Path: ExpressibleByStringLiteral {
                    public init(stringLiteral value: String) {}
                }
                public enum Vendor {}
                extension Vendor {
                    public struct Path {
                        public init(_ api: any Unknown) {}
                    }
                }
                extension Vendor.Path {
                    public var count: Int { 0 }
                }
                extension Path {
                    public var count: Int { 0 }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source))
            #expect(plan.calls.contains { $0.declaration == "Path.count" })
            #expect(!plan.calls.contains { $0.declaration == "Vendor.Path.count" })
            #expect(plan.refusals.contains { $0.declaration == "Vendor.Path.count" })
        }

        @Test
        func `two declarations with one call are told apart, or listed with the other`() {
            let source = """
                public struct Lazy<Value> {
                    public init(_ build: @escaping @autoclosure () -> Value) {}
                    public init(_ build: @escaping () -> Value) {}
                }
                extension Swift.BidirectionalCollection where Element: Hashable {
                    public func trimmed(_ set: Set<Element>) -> SubSequence { self[...] }
                }
                extension Swift.Collection where Element: Hashable {
                    public func trimmed(_ set: Set<Element>) -> SubSequence { self[...] }
                }
                public enum Either<Left: ~Escapable, Right> {
                    case left(Right)
                }
                extension Either {
                    public var other: Right? { nil }
                }
                extension Either where Left: Copyable & ~Escapable {
                    public var other: Right? { nil }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            let overloads = plan.calls.filter { $0.declaration.hasPrefix("Lazy.init(_: ") }
            #expect(Swift.Set(overloads.map(\.declaration)) == ["Lazy.init(_: Value)", "Lazy.init(_: () -> Value)"])
            let lazy = overloads.map(\.expression)
            #expect(lazy.count == 2)
            #expect(lazy.contains { $0.hasPrefix("Lazy<Int>(Self.") })
            #expect(lazy.contains { $0.hasPrefix("Lazy<Int>({ Self.") })
            let collection = plan.calls.first { $0.declaration == "Swift.Collection.trimmed(_:)" }
            let receiver = collection?.uses.first.flatMap { name in plan.values.first { $0.name == name } }
            #expect(receiver?.type == "Set<Int>")
            let refused = plan.refusals.filter { $0.declaration.hasPrefix("Either.other") }
            #expect(refused.map(\.declaration) == ["Either.other where Left: Copyable"])
            #expect(refused.map(\.reason) == ["its call is the same as another declaration's, and no standard type tells them apart"])
            #expect(refused.map(\.detail) == ["Either.other"])
        }

        @Test
        func `a generic parameter constrained to the package's own protocol gets a type of the package that conforms`() {
            let source = """
                public enum Logic {
                    public protocol `Protocol` { static var unknown: Self { get } }
                    public static func not<T: `Protocol`>(_ value: T) -> T { value }
                    public static func both<T: Logic.`Protocol` & Sendable>(_ a: T, _ b: T) -> T { a }
                    public static func make<T: Maker>(_ maker: T) -> Int { 0 }
                }
                extension Swift::Optional: Logic.`Protocol` where Wrapped == Bool {
                    public static var unknown: Self { nil }
                }
                public protocol Maker {}
                public protocol Fancy: Maker {}
                public struct Plant: Fancy {
                    public init() {}
                }
                extension Logic.`Protocol` {
                    public var known: Bool { true }
                }
                public enum Seek {}
                extension Seek { public typealias `Protocol` = _SeekProtocol }
                public protocol _SeekProtocol {}
                extension Swift.String: Seek.`Protocol` {}
                public func seek<T: Seek.`Protocol`>(_ value: T) -> Int { 0 }
                public protocol Initiable { init() }
                extension Swift::Array: Initiable {}
                public func fresh<T: Initiable>(_ type: T.Type) -> Int { 0 }
                public protocol Making<Element> { associatedtype Element }
                public struct Witness<Element>: Making {
                    public init(make: @escaping () -> Element) {}
                    public init<Source: Making>(source: Source) where Source.Element == Element {}
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            let calls = Dictionary(uniqueKeysWithValues: plan.calls.map { ($0.declaration, $0.expression) })
            #expect(calls["Logic.not(_:)"]?.hasSuffix(" as Swift.Optional<Swift.Bool>)") == true)
            #expect(calls["Logic.both(_:_:)"]?.hasSuffix(" as Swift.Optional<Swift.Bool>)") == true)
            #expect(calls["Logic.make(_:)"]?.hasPrefix("(Logic.make(Self.") == true)
            #expect(calls["Logic.`Protocol`.known"] != nil)
            #expect(calls["seek(_:)"]?.hasPrefix("(seek(Self.") == true)
            let argument = plan.calls.first { $0.declaration == "seek(_:)" }?.uses.first.flatMap { name in plan.values.first { $0.name == name } }
            #expect(argument?.type == "String")
            #expect(calls["fresh(_:)"]?.contains("fresh(Self.") == true)
            let type = plan.calls.first { $0.declaration == "fresh(_:)" }?.uses.first.flatMap { name in plan.values.first { $0.name == name } }
            #expect(type?.expression == "Array<Int>.self")
            #expect(calls["Witness.init(source:)"]?.contains("Witness<Int>(source: Self.") == true)
            #expect(plan.refusals.isEmpty)
        }

        private static func calls(_ source: String) -> [String: String] {
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            return Dictionary(plan.calls.map { ($0.declaration, $0.expression) }) { first, _ in first }
        }

        @Test
        func `a type written in the Swift module is not taken for one the package nests`() {
            let calls = Self.calls(
                """
                public enum Web { public struct String { public init() {} } }
                public enum Sheet { public struct String {} }
                extension Web {
                    public struct Ident {
                        public init(_ value: Swift.String) {}
                        public static func make(_ value: Swift.String) -> Int { 0 }
                    }
                }
                """
            )
            #expect(calls["Web.Ident.make(_:)"]?.contains("Web.Swift") == false)
            #expect(calls["Web.Ident.init(_:)"]?.contains("Web.Swift") == false)
        }

        @Test
        func `a case whose name a protocol's static property also has is not used to make a value`() {
            let source = """
                public protocol Global {}
                extension Global { public static var initial: Self { fatalError() } }
                public enum Flex: Global {
                    case initial
                    case auto
                }
                public func read(_ value: Flex) -> Int { 0 }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            #expect(plan.values.contains { $0.expression == "Flex.auto" })
            #expect(!plan.values.contains { $0.expression == "Flex.initial" })
        }

        @Test
        func `a defaulted argument without a label is passed when an unlabeled one follows`() {
            let calls = Self.calls(
                """
                public enum Sheet {
                    public static func layer(_ name: Int = 0, _ rules: () -> Int) -> Int { 0 }
                }
                """
            )
            #expect(calls["Sheet.layer(_:_:)"]?.contains("layer(Self.") == true)
        }

        @Test
        func `an overload whose required arguments read as another's passes a defaulted one of its own`() {
            let calls = Self.calls(
                """
                public struct Frame {
                    public init() {}
                    public func margin(block: Int? = nil, inline: Int? = nil) -> Int { 0 }
                    public func margin(start: Int? = nil, end: Int? = nil) -> Int { 0 }
                }
                """
            )
            #expect(calls["Frame.margin(block:inline:)"]?.contains("margin(block: ") == true)
            #expect(calls["Frame.margin(start:end:)"]?.contains("margin(start: ") == true)
        }

        @Test
        func `an overload with no label of its own passes the defaulted ones that tell it from each rival`() {
            let calls = Self.calls(
                """
                public struct Frame {
                    public init() {}
                    public func inset(top: Int? = nil, horizontal: Int? = nil) -> Int { 0 }
                    public func inset(top: Int? = nil, leading: Int? = nil) -> Int { 0 }
                    public func inset(vertical: Int? = nil, horizontal: Int? = nil) -> Int { 0 }
                }
                """
            )
            let call = calls["Frame.inset(top:horizontal:)"]
            #expect(call?.contains("inset(top: ") == true)
            #expect(call?.contains(", horizontal: ") == true)
        }

        @Test
        func `a member of a standard protocol extended for one element is called on a collection of it`() {
            let calls = Self.calls(
                """
                extension RangeReplaceableCollection<UInt8> {
                    public init(flag: Bool) { self.init() }
                }
                """
            )
            #expect(calls["RangeReplaceableCollection<UInt8>.init(flag:)"]?.contains("Array<UInt8>(flag: ") == true)
        }

        @Test
        func `a defaulted closure that answers an optional of a generic parameter is passed`() {
            let calls = Self.calls(
                """
                public struct Box<Content> {
                    public init(tag: Int, content: () -> Content? = { Never?.none }) {}
                }
                """
            )
            #expect(calls.values.contains { $0.contains("content: {") })
        }

        @Test
        func `a value of a dependency's type is made by an initializer no trait gates`() {
            let dependency = """
                public struct Address {
                    #if Coder
                        public init(scheme: Int) {}
                    #endif
                    public init(unchecked value: String) {}
                }
                """
            var types = Rule.Counted.types(in: "")
            types.merge(.known(in: dependency, module: "Web", traits: ["Coder"]))
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: "public func read(_ address: Address) -> Int { 0 }"), types: types)
            #expect(plan.values.contains { $0.expression.hasPrefix("Address(unchecked: ") })
            #expect(!plan.values.contains { $0.expression.hasPrefix("Address(scheme: ") })
        }

        @Test
        func `a protocol written with its primary associated types is matched with them`() {
            let calls = Self.calls(
                """
                public protocol Feed<Element, Failure> { associatedtype Element; associatedtype Failure: Error }
                public struct Bytes: Feed {
                    public typealias Element = UInt8
                    public typealias Failure = Never
                    public init() {}
                }
                public func read<Input: Feed<UInt8, Never>>(_ input: Input) -> Int { 0 }
                public func count<Items: Sequence<UInt8>>(_ items: Items) -> Int { 0 }
                """
            )
            #expect(calls["read(_:)"]?.hasPrefix("(read(Self.") == true)
            #expect(calls["count(_:)"]?.hasPrefix("(count(Self.") == true)
        }

        @Test
        func `a conforming type's typealias answers a same-type requirement on its associated type`() {
            let calls = Self.calls(
                """
                public protocol Carrier { associatedtype Underlying }
                public struct Code: Carrier { public init() {} }
                extension Code { public typealias Underlying = UInt8 }
                extension Carrier where Underlying == UInt8 { public var byte: UInt8 { 0 } }
                """
            )
            #expect(calls["Carrier.byte"] != nil)
        }

        @Test
        func `a generic type that conforms takes the element the requirement names`() {
            let source = """
                public protocol Feed<Element> { associatedtype Element }
                public struct Byte: Equatable { public init() {} }
                extension Swift::ArraySlice: Feed where Element: Equatable {}
                public func read<Input: Feed>(_ input: Input) -> Int where Input.Element == Byte { 0 }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            let read = plan.calls.first { $0.declaration == "read(_:)" }
            let argument = read?.uses.first.flatMap { name in plan.values.first { $0.name == name } }
            #expect(argument?.type == "ArraySlice<Byte>")
        }

        @Test
        func `a receiver generic over a conforming type is built, and its members are called`() {
            let calls = Self.calls(
                """
                public protocol Feed<Element> { associatedtype Element }
                public struct Byte: Equatable { public init() {} }
                extension Swift::ArraySlice: Feed where Element: Equatable {}
                public struct Coder<Input: Feed<Byte> & Sendable> {
                    public init() {}
                    public func parse() -> Int { 0 }
                }
                """
            )
            #expect(calls["Coder.init()"] == "Coder<ArraySlice<Byte>>()")
            #expect(calls["Coder.parse()"] != nil)
        }

        @Test
        func `a value generic of a type is given a number, not read as a protocol`() {
            let calls = Self.calls(
                """
                public struct Inline<let count: Int> {
                    public init() {}
                    public func length() -> Int { count }
                }
                """
            )
            #expect(calls["Inline.init()"] == "Inline<2>()")
            #expect(calls["Inline.length()"] != nil)
        }

        @Test
        func `a type named with its module is not a nested type that ends in the same name`() {
            let source = """
                public enum Git { public struct Path { public init() {} } }
                extension Git { public static func paths(at directory: Path::Path) -> Int { 0 } }
                """
            var types = Rule.Counted.types(in: source)
            types.merge(.known(in: "public struct Path { public init() {} }", module: "Path"))
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            let argument = plan.calls.first { $0.declaration == "Git.paths(at:)" }?.uses.first.flatMap { name in plan.values.first { $0.name == name } }
            #expect(argument?.type == "Path::Path")
            #expect(plan.imports == ["Path"])
            #expect(!Rule.Counted.plan(Rule.Counted.declarations(in: source)).calls.contains { $0.declaration == "Git.paths(at:)" })
        }

        @Test
        func `a value that another module's extension offers imports that module`() {
            let source = """
                public struct Color { public init(_ value: Int) {} }
                extension Color { public var value: Int { 0 } }
                """
            var types = Rule.Counted.types(in: source)
            types.merge(.known(in: "extension Color { public static let gray: Color = Color(1) }", module: "Theme"))
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(plan.values.contains { $0.expression == "Color.gray" } == plan.imports.contains("Theme"))
            #expect(plan.calls.contains { $0.declaration == "Color.value" })
        }

        @Test
        func `a type of the package's Test Support target conforms, and its module is imported`() {
            let source = """
                public protocol Feed {}
                public func read<Input: Feed>(_ input: Input) -> Int { 0 }
                """
            var types = Rule.Counted.types(in: source)
            types.merge(.known(in: "public struct Sample: Feed { public init() {} }", module: "Kit_Test_Support"))
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(plan.calls.map(\.declaration) == ["read(_:)"])
            #expect(plan.imports == ["Kit_Test_Support"])
            let manifest = Rule.Counted.Manifest(
                """
                let package = Package(
                    name: "kit",
                    products: [.library(name: "Kit Test Support", targets: ["Kit Test Support"])],
                    targets: [.target(name: "Kit Test Support", path: "Tests/Support")]
                )
                """
            )
            #expect(manifest.supporting.map(\.path.description) == ["Tests/Support"])
        }

        @Test
        func `a call whose result a count cannot keep is listed, not written`() {
            let source = """
                public struct View: ~Copyable, ~Escapable {
                    public init() {}
                }
                public struct Box {
                    public init() {}
                    public var view: Int { mutating _read { yield 0 } }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            #expect(plan.calls.map(\.declaration) == ["Box.init()"])
            #expect(Set(plan.refusals.map(\.declaration)) == ["View.init()", "Box.view"])
        }

        @Test
        func `subscripts and operators are counted, actor members listed, and macros left out`() {
            let source = """
                public struct Grid: Sendable {
                    public init() {}
                    public subscript(row: Int) -> Int { 0 }
                    public subscript(at index: Int) -> Int { 0 }
                    public static func + (lhs: Grid, rhs: Grid) -> Grid { lhs }
                    public static func += (lhs: inout Grid, rhs: Grid) {}
                    public static prefix func - (operand: Grid) -> Grid { operand }
                }
                public postfix func % (value: Double) -> Int { 0 }
                public actor Store {
                    public init() {}
                    public func read() -> Int { 0 }
                    public nonisolated func name() -> String { "" }
                }
                @freestanding(expression)
                public macro Splat(_ value: Int) -> Int = #externalMacro(module: "M", type: "S")
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            let calls = Dictionary(uniqueKeysWithValues: plan.calls.map { ($0.declaration, $0) })
            let refused = Dictionary(uniqueKeysWithValues: plan.refusals.map { ($0.declaration, $0.reason) })
            #expect(calls["Grid.subscript(_:)"]?.expression.hasSuffix("[Self.value1]") == true)
            #expect(calls["Grid.subscript(at:)"]?.expression.hasSuffix("[at: Self.value1]") == true)
            #expect(calls["Grid.+(_:_:)"]?.expression.hasPrefix("(Self.") == true)
            #expect(calls["Grid.+=(_:_:)"]?.expression.hasPrefix("(argument1 += Self.") == true)
            #expect(calls["Grid.prefix -(_:)"]?.expression.hasPrefix("(-Self.") == true)
            #expect(calls["postfix %(_:)"]?.expression.hasSuffix("%)") == true)
            #expect(calls["Store.init()"]?.expected == 1)
            #expect(calls["Store.name()"] != nil)
            #expect(refused["Store.read()"] == "a member isolated to an actor, called with await")
            #expect(calls["Splat(_:)"] == nil)
            #expect(refused["Splat(_:)"] == nil)
        }

        @Test
        func `a suite imports what its target imports publicly, and its values may be of types that are not Sendable`() {
            let source = """
                public import Foundation
                @_exported import Kit_Core
                internal import Darwin
                import struct Swift.Int
                extension Foundation.TimeInterval { public static var minute: Foundation.TimeInterval { 60 } }
                """
            #expect(Rule.Counted.imports(in: source) == ["Foundation", "Kit_Core"])
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: "public func top(_ flag: Bool) -> Int { 0 }"))
            let suite = Rule.Counted.Suite(module: "Kit", imports: ["Foundation"], plan: plan)
            #expect(suite.text.contains("    import Foundation\n"))
            #expect(suite.text.contains("nonisolated(unsafe) private static let value1: Swift.Bool = true"))
        }

        @Test
        func `a suite imports under canImport what its target imports inside an #if block`() {
            let source = """
                #if Kit_Dates
                    public import Dates
                    internal import Hidden
                    #if os(Linux)
                        @_exported import Kit_Linux
                    #endif
                #endif
                public import Foundation
                """
            #expect(Rule.Counted.imports(in: source) == ["Foundation"])
            #expect(Rule.Counted.guarded(in: source) == ["Dates", "Kit_Linux"])
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: "public func top(_ flag: Bool) -> Int { 0 }"))
            let suite = Rule.Counted.Suite(module: "Kit", imports: ["Foundation"], guarded: ["Dates", "Foundation"], plan: plan)
            #expect(suite.text.contains("    #if canImport(Dates)\n        import Dates\n    #endif\n"))
            #expect(!suite.text.contains("canImport(Foundation)"))
        }

        @Test
        func `a scratch test target takes the products of the package that its hand-written files import`() {
            let manifest = """
                let package = Package(
                    name: "kit",
                    products: [
                        .library(name: "Kit", targets: ["Kit"]),
                        .library(name: "Kit Standard Library Integration", targets: ["Kit Standard Library Integration"]),
                    ],
                    targets: [
                        .target(name: "Kit"),
                        .target(name: "Kit Standard Library Integration"),
                    ]
                )
                """
            let written = """
                #if (os(macOS) || os(Linux)) && !DEBUG
                    import Kit_Standard_Library_Integration
                    internal import Testing
                #endif
                """
            #expect(Rule.Counted.written(in: written) == ["Kit_Standard_Library_Integration", "Testing"])
            let libraries = Rule.Counted.Manifest(manifest).libraries
            let products = Rule.Counted.Scratch.products(libraries, imported: ["Kit": Swift.Set(Rule.Counted.written(in: written))])
            #expect(products == ["Kit": ["Kit Standard Library Integration"]])
            let scratch = Rule.Counted.Scratch.manifest(package: "kit", libraries: libraries, products: products)
            let line = ".product(name: \"Kit Standard Library Integration\", package: \"kit\"),"
            #expect(scratch.ranges(of: line).count == 2)
        }

        @Test
        func `a hand-written file the compiler refuses is named, so its target's generated calls still count`() {
            let output = """
                /x/allocations/Tests/Kit Allocations/Written/Written Allocations+Codable Tests.swift:5:12: error: no such module 'Kit_Other'
                /x/allocations/Tests/Kit Allocations/Kit Allocations.swift:40:12: warning: unused
                """
            #expect(
                Rule.Counted.Outcome.written(output, test: "Kit Allocations")
                    == "Tests/Allocations/Kit/Allocations+Codable Tests.swift:5:12: error: no such module 'Kit_Other'"
            )
            #expect(Rule.Counted.Outcome.written(output, test: "Kit Core Allocations") == nil)
        }

        @Test
        func `a static property of an extension that gives the generic arguments is a value of that type only`() {
            let source = """
                public struct Box<A> {
                    public let value: A
                    public init(value: A) { self.value = value }
                }
                extension Box<String> {
                    public static let word: Self = .init(value: "word")
                }
                public func size(of box: Box<Int>) -> Int { box.value }
                public func length(of box: Box<String>) -> Int { box.value.count }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            let ints = plan.values.filter { $0.type.hasPrefix("Box<") && $0.type.contains("Int") }
            #expect(!ints.isEmpty)
            #expect(!ints.contains { $0.expression.hasSuffix(".word") })
            #expect(plan.values.contains { $0.type.contains("String") && $0.expression.hasSuffix(".word") })
            #expect(plan.calls.contains { $0.declaration == "size(of:)" })
        }

        @Test
        func `a call refused for a generic parameter the compiler could not infer is counted by hand`() {
            let unbound = Rule.Counted.Refusal.reason(refused: "generic parameter 'Tag' could not be inferred")
            #expect(unbound == Rule.Counted.Refusal.unbound)
            #expect(Rule.Counted.Refusal.Cause(reason: unbound) == .hand)
            #expect(Rule.Counted.Refusal.reason(refused: "cannot find 'Kit' in scope") == Rule.Counted.Refusal.refused)
            #expect(Rule.Counted.Refusal.reason(refused: nil) == Rule.Counted.Refusal.refused)
        }

        @Test
        func `the calls hand-written counted calls name are read from their record lines`() {
            let text = """
                extension Allocations {
                    @Test func `a`() { Self.record("Kit.run(_:)", expected: 0) { Benchmark.consume(1) } }
                    @Test func `b`() { Self.record("Kit.size", expected: 1) { Benchmark.consume(2) } }
                }
                """
            #expect(Rule.Counted.recorded(in: text) == ["Kit.run(_:)", "Kit.size"])
        }

        @Test
        func `a record name written as two literals joined by plus is one name`() {
            let text = """
                Self.record(
                    "Kit.matrix(a: Int, "
                        + "b: Int)",
                    expected: 0
                ) {}
                """
            #expect(Rule.Counted.recorded(in: text) == ["Kit.matrix(a: Int, b: Int)"])
        }

        @Test
        func `the record of another receiver is no counted call`() {
            let text = """
                extension Allocations {
                    @Test func `a`() {
                        Issue.record("decoding failed")
                        Testing::Issue.record("the service did not fail")
                        timing.record("blur", seconds: 1)
                        Allocations.record("Kit.run(_:)", expected: 0) {}
                        record("Kit.size", expected: 1) {}
                    }
                }
                """
            #expect(Rule.Counted.recorded(in: text) == ["Kit.run(_:)", "Kit.size"])
        }

        @Test
        func `a record line wrapped after its parenthesis still names its call`() {
            let text = """
                extension Allocations {
                    @Test func `a`() {
                        Self.record(
                            "Kit.Request.init(width:height:)",
                            expected: 7
                        ) { Benchmark.consume(1) }
                    }
                    @Test func `b`() { Self.record( "Kit.size", expected: 1) { Benchmark.consume(2) } }
                    func record(_ call: String) {}
                }
                """
            #expect(Rule.Counted.recorded(in: text) == ["Kit.Request.init(width:height:)", "Kit.size"])
        }

        @Test
        func `a declaration that returns or holds Never is absent, not listed as not counted`() {
            let source = """
                extension Kit {
                    public static func main() -> Never { fatalError() }
                    public static func main(arguments: [String]) -> Swift.Never { fatalError() }
                    public var body: Never { fatalError() }
                    public func run() -> Int { 0 }
                }
                """
            let spelled = Rule.Counted.declarations(in: source).map(\.spelled)
            #expect(spelled == ["Kit.run()"])
        }

        @Test
        func `a declaration under hasFeature is decided by the compiler of the count, and Embedded is left out`() {
            let source = """
                extension Kit {
                    #if hasFeature(VariadicEnum)
                        public func variadic() -> Int { 0 }
                    #endif
                    #if hasFeature(Embedded)
                        public func embedded() -> Int { 0 }
                    #endif
                }
                """
            let declarations = Rule.Counted.declarations(in: source)
            #expect(declarations.map(\.spelled) == ["Kit.variadic()"])
            #expect(declarations.first?.condition == "(hasFeature(VariadicEnum))")
            let decided = ["(hasFeature(VariadicEnum))": false]
            #expect(Rule.Counted.Platform.absent(declarations, decided: decided) == ["Kit.variadic()"])
        }

        @Test
        func `an absent overload is named by its signature, as its count names it`() {
            let source = """
                extension Kit {
                    #if hasFeature(VariadicEnum)
                        public static func pick(_ value: Int, _ other: Int) -> Int { 0 }
                        public static func pick(_ value: String, _ other: Int) -> Int { 0 }
                        public func single() -> Int { 0 }
                    #endif
                }
                """
            let declarations = Rule.Counted.declarations(in: source)
            let decided = ["(hasFeature(VariadicEnum))": false]
            #expect(
                Rule.Counted.Platform.absent(entries: declarations, decided: decided)
                    == ["Kit.pick(_: Int, _: Int)", "Kit.pick(_: String, _: Int)", "Kit.single()"]
            )
        }

        @Test
        func `a package's own type with a standard name is counted as its own, and a span is counted by hand`() {
            let source = """
                public struct String: ~Copyable {
                    public init(ascii: StaticString) {}
                    public var count: Int { 0 }
                    public var span: Swift.Span<UInt8> { fatalError() }
                }
                """
            var types = Rule.Counted.types(in: source)
            types.shadowing = Rule.Counted.Types.shadowing(in: source, module: "Kit")
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(plan.values.map(\.type) == ["StaticString", "Kit::String"])
            #expect(Rule.Counted.qualified("Kit::String") == "Kit::String")
            #expect(plan.calls.map(\.declaration).sorted() == ["String.count", "String.init(ascii:)"])
            #expect(plan.refusals.map(\.declaration) == ["String.span"])
            #expect(plan.refusals.map(\.reason) == ["returns a nonescapable value, which a count cannot keep"])
        }

        @Test
        func `a tagged value of a package's own String is built by its initializer, not from a literal`() {
            let source = """
                public struct Tagged<Tag: ~Copyable, Underlying: ~Copyable> {}
                public struct String: ~Copyable {}
                extension Tagged where Underlying == String, Tag: ~Copyable {
                    public init(ascii: StaticString) { fatalError() }
                    public var count: Int { 0 }
                }
                """
            var types = Rule.Counted.types(in: source)
            types.shadowing = Rule.Counted.Types.shadowing(in: source, module: "Kit")
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(plan.values.map(\.type) == ["StaticString", "Tagged<Int, Kit::String>"])
            #expect(plan.values.map(\.expression).last == "Tagged<Int, Kit::String>(ascii: Self.value1)")
        }

        @Test
        func `an alias to a type of its own name in another module ends`() {
            let source = """
                public enum ISO { public enum `9899` {} }
                extension ISO.`9899` {
                    public struct String {
                        public typealias Borrowed = String::String.Borrowed
                        public func copy<T: Borrowed>(_ value: T) -> Int { 0 }
                    }
                }
                extension ISO.`9899`.String: Borrowed {}
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            #expect(plan.calls.map(\.declaration) + plan.refusals.map(\.declaration) == ["ISO.`9899`.String.copy(_:)"])
        }

        @Test
        func `a hand-written file is copied under a name no generated file has, with its folders in the name`() {
            let generated = Rule.Counted.Scratch.test("Kit") + ".swift"
            #expect(Rule.Counted.Scratch.written(generated) == "Written/Written Kit Allocations.swift")
            #expect(Rule.Counted.Scratch.written("Parse/Platform.swift") == "Written/Parse/Written Parse Platform.swift")
        }

        @Test
        func `a declaration keeps the platform condition it is declared under`() {
            let source = """
                #if canImport(SwiftUI)
                    extension Kit {
                        public func view() -> Int { 0 }
                        #if os(macOS) || os(iOS)
                            public func apple() -> Int { 0 }
                        #else
                            public func other() -> Int { 0 }
                        #endif
                    }
                #endif
                extension Kit {
                    #if Coder
                        public func coded() -> Int { 0 }
                    #elseif os(Linux)
                        public func linux() -> Int { 0 }
                    #endif
                    public func everywhere() -> Int { 0 }
                }
                """
            let conditions = Dictionary(
                Rule.Counted.declarations(in: source).map { ($0.spelled, $0.condition) },
                uniquingKeysWith: { first, _ in first }
            )
            #expect(conditions["Kit.view()"] == "(canImport(SwiftUI))")
            #expect(conditions["Kit.apple()"] == "(canImport(SwiftUI)) && (os(macOS) || os(iOS))")
            #expect(conditions["Kit.other()"] == "(canImport(SwiftUI)) && !(os(macOS) || os(iOS))")
            #expect(conditions["Kit.coded()"] == .some(nil))
            #expect(conditions["Kit.linux()"] == "(os(Linux))")
            #expect(conditions["Kit.everywhere()"] == .some(nil))
        }

        @Test
        func `a record names a declaration whose twin is under a disabled trait`() {
            let source = """
                #if Tagged
                    extension Kit {
                        public typealias Index = Tagged
                        public func distance(from start: Index) -> Int { 0 }
                    }
                #endif
                #if !Tagged
                    extension Kit {
                        public typealias Index = Ordinal
                        public func distance(from start: Index) -> Int { 0 }
                        public func only() -> Int { 0 }
                    }
                #endif
                """
            let declarations = Rule.Counted.declarations(in: source, traits: ["Tagged"], flags: true)
            #expect(Rule.Counted.entries(recorded: ["Kit.distance(from:)"], in: declarations) == ["Kit.distance(from:)": "Kit.distance(from:)"])
            let plan = Rule.Counted.plan(declarations)
            #expect(plan.calls.map(\.declaration) + plan.refusals.map(\.declaration) == ["Kit.distance(from:)"])
            #expect(
                Rule.Counted.Platform.absent(entries: declarations, decided: ["(true)": true, "(!true)": false])
                    == ["Kit.only()"]
            )
        }

        @Test
        func `a declaration under a custom compilation condition is absent when the compiler says it does not hold`() {
            let source = """
                extension Kit {
                    #if SHADER
                        public func shaded() -> Int { 0 }
                    #endif
                    public func everywhere() -> Int { 0 }
                }
                """
            let declarations = Rule.Counted.declarations(in: source, flags: true)
            #expect(declarations.first?.condition == "(SHADER)")
            #expect(Rule.Counted.Platform.absent(entries: declarations, decided: ["(SHADER)": false]) == ["Kit.shaded()"])
        }

        @Test
        func `overloads that differ only by their where clause are named and recorded with it`() {
            let source = """
                extension Kit where S: ~Copyable {
                    public func drop(_ count: Int) where S == Ring {}
                    public func drop(_ count: Int) where S == Ring.Bounded {}
                    public func take() -> Int { 0 }
                }
                """
            let declarations = Rule.Counted.declarations(in: source)
            let names = Rule.Counted.Names(declarations)
            #expect(
                declarations.map(names.name(of:))
                    == ["Kit.drop(_: Int) where S == Ring", "Kit.drop(_: Int) where S == Ring.Bounded", "Kit.take()"]
            )
            #expect(
                Rule.Counted.entries(recorded: ["Kit.drop(_: Int) where S == Ring.Bounded", "Kit.drop(_:)", "Kit.take()"], in: declarations)
                    == [
                        "Kit.drop(_: Int) where S == Ring.Bounded": "Kit.drop(_: Int) where S == Ring.Bounded",
                        "Kit.drop(_:)": "Kit.drop(_:)",
                        "Kit.take()": "Kit.take()",
                    ]
            )
        }

        @Test
        func `a condition a compiler decides is not held or excluded without one`() {
            #expect(Rule.Counted.Declaration.holds("(!(true))") == false)
            #expect(Rule.Counted.Declaration.holds("(true) && (os(Linux))") == nil)
            #expect(Rule.Counted.Declaration.holds("(false || SHADER) && !(true)") == false)
            #expect(Rule.Counted.Declaration.holds("(true) || canImport(SwiftUI)") == true)
        }

        @Test
        func `a call written over several lines keeps every later line with its own call`() {
            let source = """
                extension Kit {
                    public static func first(_ token: Token) -> Int { 0 }
                    public static func second() -> Int { 0 }
                }
                """
            let plan = Rule.Counted.plan(
                Rule.Counted.declarations(in: source),
                types: .init(values: ["Token": "Token(\n1,\n2\n)"])
            )
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: plan)
            let lines = suite.text.split(separator: "\n", omittingEmptySubsequences: false)
            let place = lines.firstIndex { $0.contains("consume(Kit.second())") }.map { $0 + 1 }
            #expect(plan.calls.count == 2)
            #expect(suite.text.contains("Token(\n1,"))
            #expect(place.flatMap { suite.owners[$0] } == plan.calls.last?.test)
        }

        @Test
        func `a condition names only the platform when it is made of platform tests`() {
            #expect(Rule.Counted.Declaration.isPlatform("canImport(SwiftUI)"))
            #expect(Rule.Counted.Declaration.isPlatform("os(macOS) || (os(Linux) && !arch(arm64))"))
            #expect(!Rule.Counted.Declaration.isPlatform("Coder"))
            #expect(!Rule.Counted.Declaration.isPlatform("Kernel && os(Windows)"))
            #expect(!Rule.Counted.Declaration.isPlatform("hasFeature(Embedded)"))
            #expect(!Rule.Counted.Declaration.isPlatform("compiler(>=6.4)"))
            #expect(!Rule.Counted.Declaration.isPlatform("!()"))
        }

        @Test
        func `a declaration whose every condition is false is absent, one with no answer is not`() {
            let source = """
                #if canImport(SwiftUI)
                    extension Kit {
                        public func view() -> Int { 0 }
                        public func both() -> Int { 0 }
                    }
                #else
                    extension Kit { public func both() -> Int { 0 } }
                #endif
                #if os(Windows)
                    extension Kit { public func windows() -> Int { 0 } }
                #endif
                """
            let declarations = Rule.Counted.declarations(in: source)
            let conditions = Set(declarations.compactMap(\.condition)).sorted()
            #expect(conditions == ["!(canImport(SwiftUI))", "(canImport(SwiftUI))", "(os(Windows))"])
            let probe = Rule.Counted.Platform.probe(conditions, module: "Kit")
            #expect(probe.contains("#if (canImport(SwiftUI))\n            print(\"platform\\t1\\ttrue\\tKit\")"))
            let output = "platform\t0\ttrue\tKit\nplatform\t1\tfalse\tKit\nplatform\t2\tfalse\tOther\n"
            let decided = Rule.Counted.Platform.decided(output, conditions: conditions, module: "Kit")
            #expect(decided == ["!(canImport(SwiftUI))": true, "(canImport(SwiftUI))": false])
            #expect(Rule.Counted.Platform.absent(declarations, decided: decided) == ["Kit.view()"])
        }

        @Test
        func `the warnings of a typecheck decide the platform conditions`() {
            let conditions = ["(os(Linux))", "(canImport(SwiftUI))"]
            let file = Rule.Counted.Platform.warnings(conditions, module: "Kit")
            #expect(file.contains("#if (os(Linux))\n#warning(\"platform\\t0\\ttrue\\tKit\")\n#else\n"))
            let output = """
                Platform.swift:2:10: warning: platform\t0\ttrue\tKit
                   |          `- warning: platform\t0\ttrue\tKit
                Platform.swift:9:10: warning: platform\t1\tfalse\tKit
                """
            let decided = Rule.Counted.Platform.decided(output, conditions: conditions, module: "Kit")
            #expect(decided == ["(os(Linux))": true, "(canImport(SwiftUI))": false])
        }

        @Test
        func `a suite writes every standard name as Swift.<name>, so a String of the counted module does not shadow it`() {
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: Self.source))
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: plan)
            let template = suite.text.split(separator: "\n").filter { !$0.contains("///") && !$0.contains("static let value") }
            for line in template {
                for name in ["String", "UInt", "Void", "print("] {
                    for range in line.ranges(of: name) where range.lowerBound > line.startIndex {
                        let before = line[line.index(before: range.lowerBound)]
                        #expect(before == "." || before.isLetter, "\(line)")
                    }
                }
            }
            #expect(Rule.Counted.qualified("[String: Int]") == "[Swift.String: Swift.Int]")
            #expect(Rule.Counted.qualified("Kit.String") == "Kit.String")
            #expect(Rule.Counted.qualified("Swift.Array<Kit.Box>?") == "Swift.Array<Kit.Box>?")
            #expect(Rule.Counted.qualified("Error::Kit") == "Error::Kit")
            #expect(Rule.Counted.qualified("(label: Int, Bool)") == "(label: Swift.Int, Swift.Bool)")
        }

        @Test
        func `an error in another package's checkout names that package, and one in the counted package's own does not`() {
            let output = """
                /w/build/allocations/.build/checkouts/picture/Sources/Picture/A.swift:3:1: error: cannot find 'x'
                /w/build/allocations/.build/checkouts/particles/Sources/Particles/B.swift:9:2: error: no member 'y'
                /w/build/allocations/.build/checkouts/Picture/Sources/Picture/C.swift:1:1: warning: unused
                """
            #expect(Rule.Counted.Outcome.dependencies(output, package: "particles") == ["picture"])
            #expect(Rule.Counted.Outcome.dependencies("/x/checkouts/kit/A.swift:1:1: error: no\n", package: "kit").isEmpty)
        }

        @Test
        func `the fleet's atoms and a Tagged over a literal type are made from their literals`() {
            let source = """
                public func cardinal(_ count: Cardinal) -> Int { 0 }
                public func ordinal(_ index: Ordinal_Primitives::Ordinal) -> Int { 0 }
                public func bytes(_ bytes: [Byte]) -> Int { 0 }
                public func codes(_ codes: Array<ASCII.Code>) -> Int { 0 }
                public func tagged(_ count: Tagged<Kit, Cardinal>) -> Int { 0 }
                public func tagged(index: Tagged<Kit, Int>) -> Int { 0 }
                public func ratio(_ value: Rational) -> Int { 0 }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source))
            #expect(plan.refusals.isEmpty, "\(plan.refusals)")
            #expect(plan.calls.count == 7)
            #expect(plan.values.contains { $0.type == "Cardinal" && $0.expression == "1" })
            #expect(plan.values.contains { $0.type == "Byte" && $0.expression == "Byte(bitPattern: 1)" })
            #expect(plan.values.contains { $0.type == "ASCII.Code" && $0.expression == "65" })
            #expect(plan.values.contains { $0.type == "Tagged<Kit, Cardinal>" && $0.expression == "1" })
            #expect(Rule.Counted.Standard.atom("Tagged<Kit, Void>") == nil)
        }

        @Test
        func `a same-type requirement that names a later generic parameter waits for its concrete type`() {
            let source = """
                public struct Pair<First, Second> {}
                public struct Iso<Source, Focus> {
                    public init() {}
                }
                extension Iso {
                    public static func unit() -> Self where Source == Pair<Void, Focus> { .init() }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), shapes: Rule.Counted.shapes(in: source))
            let unit = plan.calls.first { $0.declaration.hasSuffix("unit()") }
            #expect(unit != nil, "\(plan.refusals)")
            #expect(unit?.expression.contains("Focus") == false, "\(unit?.expression ?? "")")
        }

        @Test
        func `a variadic parameter is given one value`() {
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: "public func sum(_ values: Int..., scale: Int) -> Int { 0 }"))
            #expect(plan.refusals.isEmpty)
            #expect(plan.calls.first?.expression.hasPrefix("sum(Self.value1, scale: Self.value1)") == true, "\(plan.calls)")
            #expect(Rule.Counted.Refusal.same.hasPrefix("its call is the same as another declaration's"))
        }

        @Test
        func `the scratch package enables every trait the package declares, and takes its targets' Swift settings`() {
            let manifest = """
                let package = Package(
                    name: "kit",
                    products: [.library(name: "Kit", targets: ["Kit"])],
                    traits: [
                        .trait(name: "Token", description: "Tokens"),
                        "Parser",
                        .default(enabledTraits: []),
                    ],
                    dependencies: [
                        .package(url: "https://github.com/rule-codes/memory", branch: "main", traits: ["Cursor"]),
                    ],
                    targets: [
                        .target(name: "Kit", swiftSettings: [.define("KIT"), .unsafeFlags(["-Onone"])]),
                    ]
                )

                for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
                    target.swiftSettings =
                        (target.swiftSettings ?? []) + [
                            .strictMemorySafety(),
                            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
                            .enableUpcomingFeature("MemberImportVisibility"),
                            .enableExperimentalFeature("Lifetimes"),
                            .treatAllWarnings(as: .error),
                        ]
                }
                """
            let read = Rule.Counted.Manifest(manifest)
            #expect(read.traits == ["Token", "Parser"])
            let libraries = read.libraries
            #expect(
                libraries.first?.settings == [
                    ".strictMemorySafety()", ".enableUpcomingFeature(\"NonisolatedNonsendingByDefault\")",
                    ".enableExperimentalFeature(\"Lifetimes\")", ".define(\"KIT\")",
                ]
            )
            let scratch = Rule.Counted.Scratch.manifest(package: "kit", libraries: libraries, traits: read.traits)
            #expect(scratch.contains(".package(url: \"https://github.com/rule-codes/kit\", branch: \"main\", traits: [\"Token\", \"Parser\"]),"))
            #expect(scratch.contains(".package(url: \"https://github.com/rule-codes/benchmark\", branch: \"main\"),"))
            #expect(scratch.contains("            swiftSettings: [\n                .strictMemorySafety(),\n"))
            #expect(scratch.contains("                .define(\"KIT\"),\n            ],\n        ),"))
            #expect(!scratch.contains("treatAllWarnings"))
            #expect(!scratch.contains("unsafeFlags"))
            #expect(!scratch.contains("MemberImportVisibility"))
        }

        @Test
        func `a Swift setting under a trait's condition is taken without the condition`() {
            let manifest = """
                let package = Package(
                    name: "kit",
                    products: [.library(name: "Kit", targets: ["Kit"])],
                    traits: [.trait(name: "Translating")],
                    targets: [
                        .target(
                            name: "Kit",
                            swiftSettings: [
                                .define("TRANSLATING", .when(traits: ["Translating"])),
                                .define("APPLE", .when(platforms: [.macOS], traits: ["Translating"])),
                            ]
                        ),
                    ]
                )
                """
            #expect(
                Rule.Counted.Manifest(manifest).libraries.first?.settings == [
                    ".define(\"TRANSLATING\")", ".define(\"APPLE\", .when(platforms: [.macOS]))",
                ]
            )
        }

        @Test
        func `a declaration under a trait's condition is present with the trait enabled, and one under its negation absent`() {
            let source = """
                #if Token
                    extension Kit { public func token() -> Int { 0 } }
                #else
                    extension Kit { public func plain() -> Int { 0 } }
                #endif
                #if Token && os(Linux)
                    extension Kit { public func linux() -> Int { 0 } }
                #endif
                #if DEBUG
                    extension Kit { public func debug() -> Int { 0 } }
                #endif
                """
            let read = Rule.Counted.declarations(in: source, traits: ["Token"])
            let conditions = Dictionary(read.map { ($0.spelled, $0.condition) }, uniquingKeysWith: { first, _ in first })
            #expect(conditions["Kit.token()"] == "(true)")
            #expect(conditions["Kit.plain()"] == "!(true)")
            #expect(conditions["Kit.linux()"] == "(true && os(Linux))")
            #expect(conditions["Kit.debug()"] == .some(nil))
            let decided = ["(true)": true, "!(true)": false, "(true && os(Linux))": true]
            #expect(Rule.Counted.Platform.absent(read, decided: decided) == ["Kit.plain()"])
            #expect(Rule.Counted.declarations(in: source).allSatisfy { $0.condition == nil })
        }

        @Test
        func `a hand-written call can count an async body, which runs on the counting thread`() {
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: Rule.Counted.plan([]))
            #expect(suite.text.contains("static func record(_ call: Swift.String, expected: Swift.UInt, _ body: () async -> Swift.Void) {"))
            #expect(suite.text.contains("let count = Self.calls(call, { scheduled = Driver.run(body) }, idle: { _ = Driver.run {} })"))
            #expect(suite.text.contains("count: count > scheduled ? count - scheduled : 0)"))
            #expect(suite.text.contains("@inline(never)\n            static func run(_ body: () async -> Swift.Void) -> Swift.UInt {"))
            #expect(suite.text.contains("if kind(of: job) != 0 { scheduled.add(1, ordering: .relaxed) }"))
            #expect(suite.text.contains("@_silgen_name(\"$ss11ExecutorJobV4kindAB4KindVvg\")"))
            #expect(!suite.text.contains("@_spi"))
            #expect(suite.text.contains("final class Driver: TaskExecutor {"))
            #expect(suite.text.contains("    import Synchronization\n"))
        }

        static let boxed = """
            public enum Kit {
                public protocol Feed: Sendable {}
                public struct Bytes: Feed { public init() {} }
                public struct Wrapper: Feed { public init(_ feed: any Feed) {} }
                public static func take(_ bytes: some Sequence<UInt8> & Sendable) -> Int { 0 }
                public static func read(_ feed: some Feed) {}
                public static func peek(_ feed: (some Feed)?) {}
                public static func keep(_ feed: any Feed, or other: (any Error)?) {}
                public static func made() -> some Sequence<UInt8> { [1] }
                public static var feed: any Feed { Bytes() }
            }
            """

        static var boxedPlan: Rule.Counted.Plan {
            Rule.Counted.plan(Rule.Counted.declarations(in: boxed), types: Rule.Counted.types(in: boxed))
        }

        @Test
        func `a some parameter is a generic parameter with its requirement`() {
            let plan = Self.boxedPlan
            let calls = Dictionary(uniqueKeysWithValues: plan.calls.map { ($0.declaration, $0) })
            let values = Dictionary(uniqueKeysWithValues: plan.values.map { ($0.name, $0) })
            #expect(calls["Kit.take(_:)"]?.uses.first.flatMap { values[$0]?.type } == "Array<UInt8>")
            #expect(calls["Kit.read(_:)"]?.uses.first.flatMap { values[$0]?.type } == "Kit.Bytes")
            #expect(calls["Kit.peek(_:)"]?.uses.first.flatMap { values[$0]?.type } == "Kit.Bytes?")
            #expect(plan.growth.contains { $0.declaration == "Kit.take(_:)" })
        }

        @Test
        func `an any parameter gets a conforming value, boxed outside the count`() {
            let plan = Self.boxedPlan
            let call = plan.calls.first { $0.declaration == "Kit.keep(_:or:)" }
            let values = Dictionary(uniqueKeysWithValues: plan.values.map { ($0.name, $0) })
            let used = call?.uses.compactMap { values[$0] } ?? []
            #expect(used.map(\.type) == ["any Kit.Feed", "(any Error)?"])
            #expect(used.first?.uses.first.flatMap { values[$0]?.type } == "Kit.Bytes")
        }

        @Test
        func `an opaque result is consumed as it is, and expects no allocation`() {
            let call = Self.boxedPlan.calls.first { $0.declaration == "Kit.made()" }
            #expect(call?.expression == "Kit.made()")
            #expect(call?.expected == 0)
        }

        @Test
        func `an existential result is consumed as it is, and expects no allocation`() {
            let call = Self.boxedPlan.calls.first { $0.declaration == "Kit.feed" }
            #expect(call?.expression == "Kit.feed")
            #expect(call?.expected == 0)
        }

        @Test
        func `a value that takes its own existential is not built from itself`() {
            let source = """
                public protocol Feed: Sendable {}
                public struct Loop: Feed {
                    public init(_ feed: any Feed) {}
                    public var count: Int { 0 }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            #expect(plan.calls.isEmpty)
            #expect(plan.refusals.map(\.declaration).sorted() == ["Loop.count", "Loop.init(_:)"])
        }
    }

    @Suite
    struct `Rule.Counted.State Tests` {
        @Test func `a reason the tool's call gave is the tool's failure, and every other one is the package's to count by hand`() {
            #expect(Rule.Counted.Refusal.Cause(reason: "its call printed no count") == .tool)
            #expect(Rule.Counted.Refusal.Cause(reason: "the compiler refused its call") == .tool)
            #expect(Rule.Counted.Refusal.Cause(reason: "its call stopped the run") == .tool)
            #expect(Rule.Counted.Refusal.Cause(reason: "its hand-written call printed no count") == .written)
            #expect(Rule.Counted.Refusal.Cause(reason: "its hand-written file does not compile") == .written)
            #expect(Rule.Counted.Refusal.Cause(reason: "no value for a parameter of type Kit.Handle") == .hand)
        }

        @Test func `a call over is red, then a tool's failure is notrun, and a count with neither is green, or empty without a call`() {
            #expect(Rule.Counted.State(counted: 3, over: 0, failed: 2) == .notrun)
            #expect(Rule.Counted.State(counted: 3, over: 1, failed: 2) == .red)
            #expect(Rule.Counted.State(counted: 3, over: 0, failed: 0) == .green)
            #expect(Rule.Counted.State(counted: 0, over: 0, failed: 0) == .empty)
        }
    }

    extension `Rule.Counted Tests` {
        @Test func `a file passes on the modules it imports publicly or re-exports, inside a condition too`() {
            let source = """
                #if canImport(Glibc)
                    @_exported public import Kit_Core
                #endif
                public import Kit_Values
                @_exported import Kit_Names
                import Kit_Inner
                internal import Kit_Hidden
                """
            #expect(Rule.Counted.passed(in: source) == ["Kit_Core", "Kit_Values", "Kit_Names"])
        }
    }

    extension `Rule.Counted Tests` {
        @Test func `a partly written type name is looked up in the types that enclose the declaration first`() {
            let source = """
                public enum Kit {
                    public enum Color {
                        public struct Space { public init() {} }
                    }
                    public struct Image {
                        public init(space: Color.Space) {}
                    }
                }
                public enum Other {
                    public enum Color {
                        public struct Space { public init(count: Int) {} }
                    }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source))
            #expect(!plan.refusals.contains { $0.declaration.hasPrefix("Kit.Image.init") })
            #expect(plan.values.contains { $0.type == "Kit.Color.Space" })
        }
    }

    extension `Rule.Counted Tests` {
        @Test func `an extension of a standard protocol written with Swift stays one, whatever a dependency calls Collection`() {
            let source = """
                extension Swift::Collection where Element == Int {
                    public var first2: Int { 0 }
                }
                """
            let shapes = ["Collection": Rule.Counted.Shape(parameters: ["Value"], requirements: [])]
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), shapes: shapes)
            #expect(plan.refusals.isEmpty)
        }
    }

    extension `Rule.Counted Tests` {
        @Test func `an extension written through a namespace typealias belongs to the type behind it`() {
            let dependency = """
                public enum Standard {
                    public enum Message {
                        public struct Request<Content> {
                            public init(count: Int) {}
                        }
                    }
                }
                public enum Web {
                    public typealias Message = Standard.Message
                }
                """
            let source = """
                extension Web.Message.Request where Content == Int {
                    public var size: Int { 0 }
                }
                public enum Router {
                    public typealias Request = Web.Message.Request<Int>
                    public static func read(_ request: Router.Request) -> Int { 0 }
                }
                """
            var types = Rule.Counted.types(in: source)
            types.merge(.known(in: dependency, module: "Standard"))
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(plan.refusals.isEmpty, "\(plan.refusals.map(\.reason))")
            #expect(plan.imports == ["Standard"])
            #expect(plan.values.contains { $0.type == "Standard.Message.Request<Int>" })
        }
    }

    extension `Rule.Counted Tests` {
        @Test func `a typealias inside a generic type keeps the arguments of the type that encloses it`() {
            let source = """
                public struct Geometry<Scalar, Space> {
                    public struct Point<let N: Int> {
                        public init() {}
                    }
                    public struct Orthotope<let N: Int> {
                        public init(center: Point<N>, scale: Scalar) {}
                    }
                    public typealias Rectangle = Orthotope<2>
                }
                public enum Picture {
                    public enum Space {}
                    public typealias Plane = Geometry<Double, Space>
                    public static func draw(_ frame: Picture.Plane.Rectangle) -> Int { 0 }
                }
                """
            let types = Rule.Counted.types(in: source)
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(!plan.refusals.contains { $0.declaration.hasPrefix("Picture.draw") }, "\(plan.refusals.map(\.reason)) \(plan.values.map(\.expression))")
        }
    }

    extension `Rule.Counted Tests` {
        @Test func `an initializer with a parameter pack is called with an empty pack`() {
            let source = """
                public protocol Drawing {}
                public struct Reader {
                    public init<each Kind: Drawing>(_ count: Int, drawings: repeat (each Kind).Type) {}
                }
                public enum Kit {
                    public static func read(_ reader: Reader) -> Int { 0 }
                }
                """
            let types = Rule.Counted.types(in: source)
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(!plan.refusals.contains { $0.declaration.hasPrefix("Kit.read") }, "\(plan.refusals.map(\.reason))")
            #expect(plan.values.contains { $0.expression == "Reader(Self.value1)" }, "\(plan.values.map(\.expression))")
        }
    }

    extension `Rule.Counted Tests` {
        @Test func `a member written after generic arguments is not given the enclosing type again`() {
            let source = """
                public struct Box<Scalar> {
                    public struct Case { public init() {} }
                    public struct Shelf {
                        public static func take(_ value: Box<Scalar>.Case) -> Int { 0 }
                    }
                }
                """
            let types = Rule.Counted.types(in: source)
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(!plan.refusals.contains { $0.declaration.hasPrefix("Box.Shelf.take") }, "\(plan.refusals.map(\.reason))")
        }
    }

    extension `Rule.Counted Tests` {
        @Test func `a typealias of a generic type that names its parameters takes the arguments the alias above it wrote`() {
            let source = """
                public enum Axis<Space> {
                    public struct Value<Scalar> {
                        public init(_ scalar: Scalar) {}
                    }
                }
                public struct Geometry<Scalar, Space> {
                    public typealias X = Axis<Space>.Value<Scalar>
                }
                public enum Kit {
                    public enum Space {}
                    public typealias Plane = Geometry<Double, Kit.Space>
                    public static func move(_ x: Kit.Plane.X) -> Int { 0 }
                }
                """
            let types = Rule.Counted.types(in: source)
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(!plan.refusals.contains { $0.declaration.hasPrefix("Kit.move") }, "\(plan.refusals.map(\.reason))")
            #expect(plan.values.contains { $0.type == "Axis<Kit.Space>.Value<Double>" }, "\(plan.values.map(\.type))")
        }
    }

    extension `Rule.Counted Tests` {
        @Test func `a generic typealias takes the arguments written on it`() {
            let source = """
                public enum Angle {
                    public enum Radian {}
                }
                public struct Marked<Tag, Underlying> {
                    public init(_ underlying: Underlying) {}
                }
                extension Angle.Radian {
                    public typealias Value<Scalar> = Marked<Angle.Radian, Scalar>
                }
                public enum Kit {
                    public static func turn(_ by: Angle.Radian.Value<Double>) -> Int { 0 }
                }
                """
            let types = Rule.Counted.types(in: source)
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(!plan.refusals.contains { $0.declaration.hasPrefix("Kit.turn") }, "\(plan.refusals.map(\.reason))")
            #expect(plan.values.contains { $0.type == "Marked<Angle.Radian, Double>" }, "\(plan.values.map(\.type))")
        }
    }

    extension `Rule.Counted Tests` {
        @Test func `a memberwise initializer a macro writes makes a value and is not counted`() {
            let source = """
                @Memberwise
                public struct Finding {
                    public let rule: Int
                    public var verdict: Verdict? = nil
                    public var known: Bool { true }
                }
                public struct Verdict {
                    public init() {}
                }
                @Memberwise
                public struct Sealed {
                    let secret: Int
                }
                public enum Kit {
                    public static func judge(_ finding: Finding) -> Int { 0 }
                    public static func open(_ sealed: Sealed) -> Int { 0 }
                }
                """
            let types = Rule.Counted.types(in: source)
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(plan.calls.contains { $0.declaration.hasPrefix("Kit.judge") }, "\(plan.refusals.map(\.reason))")
            #expect(plan.refusals.contains { $0.declaration.hasPrefix("Kit.open") })
            #expect(!plan.calls.contains { $0.declaration.hasPrefix("Finding.init") })
            #expect(plan.values.contains { $0.expression == "Finding(rule: Self.value1)" }, "\(plan.values.map(\.expression))")
        }
    }

    extension `Rule.Counted Tests` {
        @Test func `key value pairs and the literal type aliases of the standard library have values`() {
            let source = """
                public enum Kit {
                    public static func pair(_ pairs: KeyValuePairs<String, Int>) -> Int { 0 }
                    public static func whole(_ value: IntegerLiteralType) -> Int { 0 }
                    public static func real(_ value: FloatLiteralType) -> Int { 0 }
                    public static func scalar(_ value: UnicodeScalar) -> Int { 0 }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source))
            #expect(plan.refusals.isEmpty, "\(plan.refusals.map(\.reason))")
            #expect(plan.values.contains { $0.type == "KeyValuePairs<String, Int>" }, "\(plan.values.map(\.type))")
        }
    }

    extension `Rule.Counted Tests` {
        @Test func `an accessor type only a static property of another type returns is called on that property`() {
            let source = """
                public enum Numeric {
                    public enum Math {
                        public struct Accessor<T> {
                            package init() {}
                        }
                    }
                }
                extension Numeric.Math.Accessor where T == Double {
                    public func sine(_ x: Double) -> Double { x }
                }
                extension Swift::Double {
                    public static var math: Numeric.Math.Accessor<Double> { .init() }
                }
                """
            let types = Rule.Counted.types(in: source)
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(plan.values.contains { $0.expression == "Swift::Double.math" }, "\(plan.values.map(\.expression))")
            #expect(plan.calls.contains { $0.declaration == "Numeric.Math.Accessor.sine(_:)" }, "\(plan.refusals.map(\.reason))")
        }

        @Test func `an operation type only a property of another type returns is made through a value of that type`() {
            let source = """
                public struct Disk {
                    public init() {}
                }
                extension Disk {
                    public struct Copy {
                        internal init(_ disk: Disk) {}
                        public func run() -> Int { 0 }
                    }
                    public var copy: Copy { Copy(self) }
                }
                """
            let types = Rule.Counted.types(in: source)
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(plan.values.contains { $0.type == "Disk.Copy" && $0.expression.hasSuffix(".copy") }, "\(plan.values.map(\.expression))")
            #expect(plan.calls.contains { $0.declaration == "Disk.Copy.run()" }, "\(plan.refusals.map(\.reason))")
        }

        @Test func `two types that only return each other have no value`() {
            let source = """
                public struct Left {
                    public var right: Right { fatalError() }
                }
                public struct Right {
                    public var left: Left { fatalError() }
                }
                """
            let types = Rule.Counted.types(in: source)
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(plan.calls.isEmpty, "\(plan.values.map(\.expression))")
        }

        @Test func `a noncopyable value a property lends is not kept, and a literal comes before a member of another type`() {
            let source = """
                public struct Buffer {
                    public init() {}
                    public var view: View { fatalError() }
                    public var name: Name { fatalError() }
                }
                public struct View: ~Copyable {
                    public func length() -> Int { 0 }
                }
                public struct Name: ExpressibleByStringLiteral {
                    public init(stringLiteral value: String) {}
                    public func length() -> Int { 0 }
                }
                """
            let types = Rule.Counted.types(in: source)
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(!plan.calls.contains { $0.declaration == "View.length()" }, "\(plan.values.map(\.expression))")
            #expect(!plan.values.contains { $0.expression.hasSuffix(".name") }, "\(plan.values.map(\.expression))")
        }

        @Test func `a generic operation type is taken from the property whose type has the arguments asked for`() {
            let source = """
                public enum Decimal {}
                extension Decimal {
                    public struct Operation<Value> {
                        internal init(_ base: Value) {}
                    }
                    public struct Narrow {
                        public init() {}
                    }
                    public struct Wide {
                        public init() {}
                    }
                }
                extension Decimal.Operation where Value == Decimal.Narrow {
                    public func add() -> Int { 0 }
                }
                extension Decimal.Operation where Value == Decimal.Wide {
                    public func subtract() -> Int { 0 }
                }
                extension Decimal.Narrow {
                    public var operation: Decimal.Operation<Self> { Decimal.Operation(self) }
                }
                extension Decimal.Wide {
                    public var operation: Decimal.Operation<Self> { Decimal.Operation(self) }
                }
                """
            let types = Rule.Counted.types(in: source)
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(plan.calls.count { $0.declaration.hasPrefix("Decimal.Operation.") } == 2, "\(plan.refusals.map(\.reason)) \(plan.values.map(\.expression))")
        }

        @Test func `an operation type nested in a generic type is made through a value of the generic type`() {
            let source = """
                public struct Complex<Scalar> {
                    public init(_ real: Scalar) {}
                }
                extension Complex {
                    public struct Math {
                        internal init() {}
                    }
                    public var math: Math { Math() }
                }
                extension Complex.Math {
                    public struct Root {
                        internal init() {}
                        public func square() -> Int { 0 }
                    }
                    public var root: Root { Root() }
                }
                """
            let types = Rule.Counted.types(in: source)
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(plan.calls.contains { $0.declaration == "Complex.Math.Root.square()" }, "\(plan.refusals.map(\.reason)) \(plan.values.map(\.expression))")
            #expect(plan.values.contains { $0.type == "Complex<Swift.Int>.Math.Root" || $0.type == "Complex<Int>.Math.Root" }, "\(plan.values.map(\.type))")
        }

        @Test func `a generic wrapper whose argument is a standard type with a conformance of the package is made`() {
            let source = """
                public protocol View {}
                extension String: View {}
                public struct Styled<Base: View> {
                    public init(base: Base) {}
                    public func color() -> Int { 0 }
                }
                """
            let types = Rule.Counted.types(in: source)
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            #expect(plan.calls.contains { $0.declaration == "Styled.color()" }, "\(plan.refusals.map(\.reason))")
        }

        @Test func `a clock, an async sequence and a value only a throwing initializer makes are given`() {
            let source = """
                public struct Token {
                    public init(name: String) throws(Failure) {}
                }
                public struct Kit {
                    public static func timed(clock: some Clock<Duration>) -> Int { 0 }
                    public static func read<S: AsyncSequence & Sendable>(_ sequence: S) -> Int where S.Element == [UInt8], S.Failure == Never { 0 }
                    public static func failing<S: AsyncSequence & Sendable>(_ sequence: S) -> Int where S.Element == [UInt8], S.Failure == Failure { 0 }
                    public static func basic(_ token: Token) -> Int { 0 }
                }
                public struct Failure: Error {}
                """
            let types = Rule.Counted.types(in: source)
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: types)
            let expressions = plan.values.map(\.expression)
            #expect(plan.calls.filter { $0.declaration.hasPrefix("Kit.") }.count == 4, "\(plan.refusals.map(\.reason))")
            #expect(expressions.contains("Swift.ContinuousClock()"), "\(expressions)")
            #expect(expressions.contains { $0.hasPrefix("AsyncStream<") && $0.hasSuffix("{ $0.finish() }") }, "\(expressions)")
            #expect(expressions.contains { $0.hasPrefix("Counted_Sequence<") && $0.hasSuffix(">()") }, "\(expressions)")
            #expect(expressions.contains { $0.hasPrefix("try! Token(name: Self.") }, "\(expressions)")
            let suite = Rule.Counted.Suite(module: "Kit", imports: [], plan: plan)
            #expect(suite.text.contains("private struct Counted_Sequence<"))
        }

        @Test func `a value is made by a declaration with no condition before one under a condition`() {
            let source = """
                public struct Client {
                    public init(limit: Int) {}
                    #if arch(wasm32)
                    public static var fetch: Client { fatalError() }
                    #endif
                    public func send() -> Int { 0 }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            #expect(plan.values.contains { $0.expression.hasPrefix("Client(limit: Self.") }, "\(plan.values.map(\.expression))")
        }

        @Test func `a module a hand-written file imports from a dependency is a product of the scratch test target`() {
            let manifest = Rule.Counted.Manifest(
                """
                let package = Package(name: "kit", dependencies: [.package(url: "https://github.com/x/types.git", branch: "main")])
                """
            )
            #expect(manifest.locations == ["types": "https://github.com/x/types.git"])
            let text = Rule.Counted.Scratch.manifest(
                package: "kit",
                libraries: [.init(product: "Kit", target: "Kit", path: "Sources/Kit", settings: [])],
                foreign: ["Kit": [(product: "Types", location: "https://github.com/x/types")]]
            )
            #expect(text.contains(".package(url: \"https://github.com/x/types\", branch: \"main\"),"))
            #expect(text.contains(".product(name: \"Types\", package: \"types\"),"))
        }

        @Test func `a type argument meets the requirements on its associated types that its conformance states`() {
            let source = """
                public protocol Writing {
                    associatedtype Buffer
                }
                public struct Byte {
                    public init() {}
                }
                public struct Literal<Buffer: RangeReplaceableCollection> where Buffer.Element == Byte {
                    public init(_ text: StaticString) {}
                }
                extension Literal: Writing {}
                public struct Deferred<Value> {
                    public init(_ make: () -> Value) {}
                }
                extension Deferred where Value: Writing {
                    public func writer() -> Int { 0 }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            let types = plan.values.map(\.type)
            #expect(plan.calls.contains { $0.declaration == "Deferred.writer()" }, "\(plan.refusals.map(\.reason))")
            #expect(types.contains("Deferred<Literal<Array<Byte>>>"), "\(types)")
            #expect(!types.contains { $0.contains("Literal<String>") }, "\(types)")
        }

        @Test func `an element that a requirement names through Self is a type of the owner`() {
            let source = """
                public enum Alphabet {
                    public struct Code {
                        public init(_ value: UInt8) {}
                    }
                }
                extension Alphabet {
                    public static func convert<C: Swift.Collection>(_ codes: C) -> Int where C.Element == Self.Code { 0 }
                }
                public struct Shelf<Item> {
                    public struct Slot {
                        public init() {}
                    }
                }
                extension Shelf {
                    public static func fill<C: Swift.Collection>(_ slots: C) -> Int where C.Element == Self.Slot { 0 }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            let declared = plan.calls.map(\.declaration)
            #expect(declared.contains("Alphabet.convert(_:)"), "\(plan.refusals.map(\.reason))")
            #expect(declared.contains("Shelf.fill(_:)"), "\(plan.refusals.map(\.reason))")
            #expect(plan.values.contains { $0.type == "Array<Alphabet.Code>" }, "\(plan.values.map(\.type))")
            #expect(plan.values.contains { $0.type == "Array<Shelf<Int>.Slot>" }, "\(plan.values.map(\.type))")
        }

        @Test func `a suite imports the module of a public import of one type`() {
            let source = """
                public import struct Kit_Byte.Byte
                internal import struct Kit_Hidden.Hidden
                import enum Kit_Plain.Plain
                #if Kit_Dates
                    public import enum Dates.Day
                #endif
                """
            #expect(Rule.Counted.imports(in: source) == ["Kit_Byte"])
            #expect(Rule.Counted.guarded(in: source) == ["Dates"])
        }

        @Test func `a type chosen for a parameter is not looked up in the scope of the declaration again`() {
            let source = """
                public protocol Writing {
                    associatedtype Output
                }
                public enum Writer {}
                extension Writer {
                    public struct Witness<Output>: Writing {
                        public init(_ write: () -> Output) {}
                    }
                }
                public struct Pair<Left, Right> {
                    public init(_ left: Left, _ right: Right) {}
                }
                extension Pair {
                    public struct Writer<Base: Writing> {
                        public init(_ base: Base) {}
                        public init(pair: Pair<Base, Right>) {}
                    }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            let declared = plan.calls.map(\.declaration)
            #expect(declared.contains("Pair.Writer.init(_:)"), "\(plan.refusals.map(\.reason))")
            #expect(declared.contains("Pair.Writer.init(pair:)"), "\(plan.refusals.map(\.reason))")
            #expect(!plan.values.contains { $0.type.contains(">.Writer.Witness") }, "\(plan.values.map(\.type))")
        }

        @Test func `an associated type that a conformance does not write is named through the conforming type`() {
            let source = """
                public protocol Writing {
                    associatedtype Failure: Error = Never
                }
                public enum Writer {}
                extension Writer {
                    public struct Plain: Writing {
                        public init() {}
                    }
                }
                public struct Deferred<Value> {
                    public init(_ make: () -> Value) {}
                }
                extension Deferred where Value: Writing {
                    public struct Writer<Failure: Error> {
                        public init(_ base: Deferred<Value>) where Failure == Value.Failure {}
                    }
                }
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            #expect(
                plan.calls.first { $0.declaration == "Deferred.Writer.init(_:)" }?.expression
                    == "Deferred<Writer.Plain>.Writer<Writer.Plain.Failure>(Self.value3)",
                "\(plan.calls.map(\.expression)) \(plan.refusals.map(\.reason))"
            )
        }

        @Test func `two types whose throwing initializers each take the other have no value, and the plan ends`() {
            let source = """
                public struct Tree {
                    public init(leaves: [Leaf]) throws(Failure) {}
                    public func count() -> Int { 0 }
                }
                public struct Leaf {
                    public init(trees: [Tree]) throws(Failure) {}
                }
                public struct Failure: Error {}
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            #expect(!plan.calls.contains { $0.declaration == "Tree.count()" }, "\(plan.values.map(\.expression))")
            #expect(plan.refusals.first { $0.declaration == "Tree.count()" }?.reason == "no value of Tree to call it on")
        }

        @Test func `a type that a cycle leads back to is made by another of its initializers`() {
            let source = """
                public struct Tree {
                    public init(leaves: [Leaf]) throws(Failure) {}
                    public init(depth: Int) throws(Failure) {}
                    public func count() -> Int { 0 }
                }
                public struct Leaf {
                    public init(trees: [Tree]) throws(Failure) {}
                }
                public struct Failure: Error {}
                """
            let plan = Rule.Counted.plan(Rule.Counted.declarations(in: source), types: Rule.Counted.types(in: source))
            #expect(plan.calls.contains { $0.declaration == "Tree.count()" }, "\(plan.refusals.map(\.reason))")
        }
    }
#endif
