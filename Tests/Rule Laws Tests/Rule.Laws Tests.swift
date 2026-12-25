#if Command
    import Git
    import Rule
    import Rule_Coverage
    import Rule_Laws
    import Testing

    @Suite
    struct `Rule.Laws Tests` {
        static func path(_ text: Swift.String) -> Git.Path { Git.Path(rawValue: text)! }

        static let library = """
            public enum Feed {}

            extension Feed {
                public protocol Ledger {
                    var count: Int { get }
                }

                public protocol Sorted: Ledger {}

                @_spi(Internals) public protocol Secret {}

                protocol Inner {}

                public struct Pair<L: Ledger> {
                    public let ledger: L
                }
            }

            public protocol _FeedStore: ~Copyable {}

            public protocol _FeedHidden {}

            extension Feed {
                public typealias Store = _FeedStore
                public typealias Both = Ledger & Sorted
            }
            """

        static func laws(_ functions: Swift.String) -> Rule.Laws {
            let support = "extension Feed {\n    public enum Laws {}\n}\n\nextension Feed.Laws {\n\(functions)\n}\n"
            return .init(supports: [(Self.path("Tests/Support/Feed.Laws.swift"), support)], libraries: [(Self.path("Sources/Feed/Feed.swift"), library)])
        }

        static func protocols(of function: Swift.String) -> [Swift.String] {
            laws(function).functions.flatMap(\.protocols)
        }

        static let sorted = "    public static func sorted(_ value: some Feed.Sorted) -> Bool { true }"
        static let store = "    public static func store<S: Feed.Store & ~Copyable>(_ value: borrowing S) -> [Violation] { [] }"
        static let count = "    public static func count<L: Feed.Ledger>(_ value: L) -> Bool { true }"

        @Test
        func `the protocols judged are those a type of another package can conform to, under their public names`() {
            let laws = Self.laws("")
            #expect(laws.protocols.map(\.name) == ["Feed.Ledger", "Feed.Sorted", "Feed.Store"])
            #expect(laws.protocols.map(\.line) == [4, 8, 19])
            #expect(laws.protocols.allSatisfy { $0.file.rawValue == "Sources/Feed/Feed.swift" })
        }

        @Test(
            arguments: [
                (count, ["Feed.Ledger"]),
                (store, ["Feed.Store"]),
                (sorted, ["Feed.Sorted"]),
                ("    public static func type<L>(_: L.Type) -> Bool where L: Feed.Ledger { true }", ["Feed.Ledger"]),
                ("    public static func pair<L>(_ pair: Feed.Pair<L>) -> Bool { true }", ["Feed.Ledger"]),
                ("    public static func both(_ value: some Feed.Both) -> Bool { true }", ["Feed.Ledger", "Feed.Sorted"]),
                ("    public static func inside(_ value: some Ledger) -> Bool { true }", ["Feed.Ledger"]),
                ("    public static func other(_ value: some Other.Ledger) -> Bool { true }", []),
            ]
        )
        func `a law belongs to each protocol its signature names, and to no other`(_ function: Swift.String, _ protocols: [Swift.String]) {
            #expect(Self.protocols(of: function) == protocols)
        }

        @Test
        func `a law in a generic type belongs to the protocol that type is bound to`() {
            let support: Rule.Laws.Source = (
                Self.path("Tests/Support/Feed.Suite.swift"),
                """
                extension Feed {
                    public struct Suite<L: Feed.Ledger> {
                        public let ledger: L
                    }
                }
                """
            )
            let other: Rule.Laws.Source = (
                Self.path("Tests/Support/Feed.Suite.violations.swift"),
                """
                extension Feed.Suite {
                    public func violations() async -> [Violation] { [] }
                }
                """
            )
            let laws = Rule.Laws(supports: [support, other], libraries: [(Self.path("Sources/Feed/Feed.swift"), Self.library)])
            #expect(laws.functions.map(\.name) == ["Feed.Suite.violations()"])
            #expect(laws.functions.map(\.protocols) == [["Feed.Ledger"]])
        }

        @Test(
            arguments: [
                ("_ store: Room.Store", ["Room.Store.Interface"]), ("_ make: Make", ["Room.Store.Interface"]), ("_ subject: Subject", ["Room.Store.Interface"]),
                ("_ room: Room", []),
            ]
        )
        func `a law that takes an @Interface type, or a Test Support type that holds one, belongs to its protocol`(_ parameter: Swift.String, _ protocols: [Swift.String]) {
            let library = """
                public struct Room { public let store: Room.Store }

                extension Room {
                    @Interface(.direct)
                    public struct Store: Store.Interface { public protocol Interface { func read() -> Int } }
                }
                """
            let support = """
                extension Room.Laws {
                    public struct Subject { public let store: Room.Store }
                    public typealias Make = () -> Room.Store
                    public static func holds(\(parameter)) -> Bool { let store: Room.Store? = nil; return store == nil }
                }
                """
            let laws = Rule.Laws(supports: [(Self.path("Room.Laws.swift"), support)], libraries: [(Self.path("Room.swift"), library)])
            #expect(laws.protocols.map(\.name) == ["Room.Store.Interface"])
            #expect(laws.functions.map(\.protocols) == [protocols])
        }

        @Test
        func `a protocol without a law function is red, by name and file`() {
            let laws = Self.laws([Self.count, Self.store].joined(separator: "\n"))
            let verdict = Rule.Laws.Verdict(laws) { _ in true }
            #expect(verdict.state == .red)
            #expect(verdict.lawless == [.init(name: "Feed.Sorted", file: Self.path("Sources/Feed/Feed.swift"), line: 8)])
            #expect(verdict.unrun.isEmpty)
        }

        @Test
        func `a law no test runs is red, by name and file, and one absent on this platform is not judged`() {
            let laws = Self.laws([Self.count, Self.store, Self.sorted].joined(separator: "\n"))
            let verdict = Rule.Laws.Verdict(laws, absent: ["Feed.Laws.store(_:)"]) { $0.name == "Feed.Laws.count(_:)" }
            #expect(verdict.state == .red)
            #expect(verdict.lawless.isEmpty)
            #expect(verdict.unrun.map { "\($0.name) \($0.file.rawValue):\($0.line)" } == ["Feed.Laws.sorted(_:) Tests/Support/Feed.Laws.swift:8"])
            #expect(verdict.absent.map(\.name) == ["Feed.Laws.store(_:)"])
        }

        @Test
        func `a package whose protocols have laws that all ran is green`() {
            let laws = Self.laws([Self.count, Self.store, Self.sorted].joined(separator: "\n"))
            #expect(Rule.Laws.Verdict(laws) { _ in true }.state == .green)
        }

        @Test
        func `a package without a public protocol does not apply, whatever laws it has`() {
            let laws = Rule.Laws(supports: [(Self.path("Laws.swift"), "extension Pair.Laws { public static func swap() -> Bool { true } }")])
            #expect(laws.names == ["Pair.Laws.swap()"])
            #expect(Rule.Laws.Verdict(laws) { _ in false }.state == .empty)
        }

        @Test
        func `a law ran when the coverage record of its own body was counted`() throws {
            let law = try #require(Self.laws(Self.count).functions.first)
            let body = try #require(law.body)
            func record(_ line: Swift.Int, _ column: Swift.Int, _ count: Swift.Int, file: Swift.String = "Tests/Support/Feed.Laws.swift") -> Rule.Coverage.Function {
                .init(target: "Tests/Support", mangled: "$s\(line)\(column)\(count)", file: file, line: line, column: column, count: count)
            }
            #expect(law.count(in: [record(body.line, body.column, 0), record(body.line, body.column, 3)]) == 3)
            #expect(law.count(in: [record(body.line, body.column + 1, 3), record(body.line, body.column, 3, file: "Other.swift")]) == nil)
        }
    }
#endif
