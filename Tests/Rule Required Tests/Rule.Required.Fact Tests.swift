#if Command
    import Rule
    import Rule_Required
    import Testing

    @Suite struct `Rule.Required.Fact Tests` {
        static func bodies(_ text: Swift.String) -> [Swift.String: Rule.Required.Fact.Body] {
            Dictionary(Rule.Required.facts(in: text).map { ($0.name, $0.body) }, uniquingKeysWith: { first, _ in first })
        }

        @Test func `an initializer that only assigns its parameters is told from one with a body of its own`() {
            #expect(Self.bodies("struct A { init(x: Int, for y: Int) { self.x = x; self.y = y } }") == ["init": .assigning])
            #expect(Self.bodies("struct A { init(x: consuming B) { unsafe self.x = consume x } }") == ["init": .assigning])
            #expect(Self.bodies("struct A { init(x: Int) { self.x = x + 1 } }") == ["init": .written])
            #expect(Self.bodies("struct A { init(x: Int) { self.y = x } }") == ["init": .written])
            #expect(Self.bodies("struct A { init() {} }") == ["init": .assigning])
        }

        @Test func `a static value is a constant when it is written with literals only`() {
            let text = """
                extension A {
                    static let one = Self(rawValue: 1)
                    static let list: [Int] = [1, -2]
                    static let code = B.C(encode: [.a, .`2`] as [B], case: .ignored)
                    static let bare = B.C()
                    static let made = compute(1)
                    static let sum = one + 1
                    static let text = "\\(one)"
                    static var shown: Int { 1 }
                }
                """
            #expect(
                Self.bodies(text) == [
                    "one": .constant, "list": .constant, "code": .constant, "bare": .stored, "made": .written, "sum": .written, "text": .written, "shown": .written,
                ]
            )
        }

        @Test func `a stored property has no body, one that observes its changes has`() {
            #expect(Self.bodies("struct A { var a = 1; var b: Int { didSet { log() } }; var c: Int { 1 } }") == ["a": .stored, "b": .written, "c": .written])
            #expect(Self.bodies("protocol P { var a: Int { get }; func f() }") == ["a": .absent, "f": .absent])
        }

        @Test func `a setter and a failable initializer are noted`() {
            let facts = Rule.Required.facts(in: "struct A { var a: Int { get { 1 } set { f(newValue) } }; init?(b: Int) { nil } }")
            #expect(facts.map(\.isSettable) == [true, false])
            #expect(facts.map(\.isFailable) == [false, true])
        }
    }
#endif
