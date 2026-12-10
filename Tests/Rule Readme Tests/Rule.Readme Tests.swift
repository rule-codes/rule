import Rule
import Rule_Readme
import Testing

@Suite
struct `Rule.Readme Tests` {
    static let manifest = """
        // swift-tools-version: 6.2
        import PackageDescription

        let package = Package(
            name: "ietf-rfc-3339",
            platforms: [.macOS(.v26), .iOS("26.0")],
            products: [
                .library(name: "IETF RFC 3339", targets: ["IETF RFC 3339"]),
                .executable(name: "rfc3339", targets: ["CLI"]),
            ],
            traits: [.trait(name: "ISO_8601"), "RFC_5322", .default(enabledTraits: [])],
            targets: [
                .target(name: "IETF RFC 3339"),
                .target(name: "IETF RFC 3339 Test Support", path: "Tests/Support"),
                .target(name: "Store Test Support"),
            ]
        )
        """

    static let laws = """
        extension Store {
            public enum Laws {}
        }

        extension Store.Laws {
            public static func violations<Database: ISO.`9075`.Database>(of database: Database) async -> [Violation] {
                var violations: [Violation] = []
                expect("a write that throws rolls back", 1, 1)
                violations.append(Violation(law: "a read sees every write before it", expected: "", actual: ""))
                return violations
            }

            public static func slug(_ words: String) -> String { words }
        }
        """

    static let interface = """
        {"repository":"rule-codes/ietf-rfc-3339","sha":"ad81bb0","modules":[{"module":"IETF_RFC_3339","symbols":[
        {"kind":"struct","name":"IETF.RFC.3339.DateTime","declaration":"struct DateTime","conformances":[]},
        {"kind":"property","name":"IETF.RFC.3339.DateTime.year","declaration":"var year: Int","conformances":[]},
        {"kind":"protocol","name":"ISO.`9075`.Database","declaration":"protocol Database","conformances":[]},
        {"kind":"protocol","name":"IETF.RFC.3339.Clock","declaration":"protocol Clock","conformances":[]}]}]}
        """

    static let row = Rule.Inventory.Row(
        repository: "rule-codes/ietf-rfc-3339",
        kind: "standard",
        description: "Use this package when you read or write Internet timestamps."
    )

    @Test
    func `the manifest gives its products, traits and platforms`() {
        let manifest = Rule.Readme.Manifest(Self.manifest)
        #expect(manifest.products == [.init(name: "IETF RFC 3339", kind: "library"), .init(name: "rfc3339", kind: "executable")])
        #expect(manifest.traits == ["ISO_8601", "RFC_5322"])
        #expect(manifest.platforms == ["macOS 26", "iOS 26.0"])
        #expect(manifest.supports == ["Tests/Support", "Sources/Store Test Support"])
    }

    @Test
    func `a law function is a public function whose result names Violation`() {
        let laws = Rule.Readme.Laws(sources: [Self.laws])
        #expect(laws.functions.map(\.name) == ["Store.Laws.violations(of:)"])
        #expect(laws.statements == ["a write that throws rolls back", "a read sees every write before it"])
        #expect(laws.covers(protocol: "ISO.`9075`.Database"))
        #expect(!laws.covers(protocol: "IETF.RFC.3339.Clock"))
    }

    @Test
    func `the README lists what the sources state and nothing else`() throws {
        let readme = Rule.Readme.render(
            repository: "rule-codes/ietf-rfc-3339",
            row: Self.row,
            manifest: .init(Self.manifest),
            interface: try .init(json: Self.interface),
            laws: .init(sources: [Self.laws])
        )
        #expect(
            readme == """
                # ietf-rfc-3339

                Use this package when you read or write Internet timestamps.

                Class: standard.

                ## Products

                - `IETF RFC 3339` (library)
                - `rfc3339` (executable)

                ## Traits

                - `ISO_8601`
                - `RFC_5322`

                ## Platforms

                - macOS 26
                - iOS 26.0

                ## Interface

                ### IETF_RFC_3339

                - `IETF.RFC.3339.Clock` (protocol)
                - `IETF.RFC.3339.DateTime` (struct)
                - `ISO.`9075`.Database` (protocol)

                ## Laws

                - `Store.Laws.violations(of:)`

                """
        )
    }

    @Test
    func `with no interface record the README has no Interface section and no protocol is judged`() {
        let laws = Rule.Readme.Laws(sources: [])
        let readme = Rule.Readme.render(repository: "rule-codes/buffer", row: nil, manifest: .init(), interface: nil, laws: laws)
        #expect(readme == "# buffer\n")
        #expect(Rule.Readme.findings(existing: readme, generated: readme, interface: nil, laws: laws).isEmpty)
    }

    @Test
    func `the check finds a different README, an unlawful protocol and an unstated bullet`() throws {
        let laws = Rule.Readme.Laws(sources: [Self.laws])
        let existing = """
            # ietf-rfc-3339

            Prose.

            ## Laws

            - A write that throws rolls back every
              statement it ran.
            - Parsing accepts `t` and `z` in either case.
            """
        let findings = Rule.Readme.findings(
            existing: existing,
            generated: "# ietf-rfc-3339\n",
            interface: try .init(json: Self.interface),
            laws: laws
        )
        #expect(
            findings == [
                .differs, .unlawful(protocol: "IETF.RFC.3339.Clock"),
                .unstated(bullet: "Parsing accepts `t` and `z` in either case."),
            ]
        )
    }

    @Test
    func `a bullet states a law strictly in order, or loosely by its long words`() {
        #expect(Rule.Readme.states("a write that throws rolls back", "A write that throws rolls back every statement.") == .strict)
        #expect(Rule.Readme.states("a read sees every write before it", "Every write before a read is seen by that read.") == .loose)
        #expect(Rule.Readme.states("a read sees every write before it", "Parsing accepts t.") == nil)
    }

    @Test
    func `a check without an interface record is not measured, never green`() {
        #expect(Rule.Readme.state(of: [], measured: true) == "green")
        #expect(Rule.Readme.state(of: [], measured: false) == "not measured")
        #expect(Rule.Readme.state(of: [.differs], measured: false) == "red")
    }

    static let pair = """
        extension Pair where First: ~Copyable, Second: ~Copyable {
            @frozen
            public enum Laws {}
        }

        extension Pair.Laws where First: Equatable & ~Copyable {
            @inlinable
            public static func equality(_ lhs: borrowing Pair<First, Second>, _ rhs: borrowing Pair<First, Second>) -> Bool {
                true
            }

            public static func identity(first make: () -> Pair<First, Second>) -> Bool { true }

            static func helper() -> Bool { true }
        }

        extension Carrier.Laws {
            public static func wrap<C: Carrier.`Protocol` & ~Copyable>(_ value: C) -> Bool { true }
        }
        """

    @Test
    func `a static Bool function in a Laws type is a law, stated by its name and labels`() {
        let laws = Rule.Readme.Laws(sources: [Self.pair])
        #expect(laws.functions.map(\.name) == ["Carrier.Laws.wrap(_:)", "Pair.Laws.equality(_:_:)", "Pair.Laws.identity(first:)"])
        #expect(laws.statements == ["equality", "identity first", "wrap"])
        #expect(laws.covers(protocol: "Carrier.`Protocol`"))
        #expect(!laws.covers(protocol: "Carrier.Bitwise.`Protocol`"))
        #expect(laws.covers(protocol: "Swift.Equatable"))
    }

    @Test
    func `overloads of one name are listed once and each covers its protocol`() {
        let laws = Rule.Readme.Laws(sources: [
            """
            extension Initialization.Laws {
                public static func determinism<T: Initialization.`Protocol`>(_ value: T, observe: (T) -> Int) -> Bool { true }
                public static func determinism<S: Initialization.Source>(_ value: S, observe: (S) -> Int) -> Bool { true }
            }
            """
        ])
        #expect(laws.functions.map(\.name) == ["Initialization.Laws.determinism(_:observe:)"])
        #expect(laws.covers(protocol: "Initialization.`Protocol`"))
        #expect(laws.covers(protocol: "Initialization.Source"))
    }
}
