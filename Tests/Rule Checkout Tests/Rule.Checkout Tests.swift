import Git
import Rule
import Rule_Checkout
import Testing

extension Rule.Checkout {
    @Suite struct Test {
        static let checkout = Rule.Checkout(
            repository: .init(owner: "rule-codes", name: "rule"),
            dependencies: ["json", "cardinal", "json"],
            targets: ["Rule Checkout", "Rule Command"],
            kinds: [.test, .source, .test]
        )

        @Test func `the same facts in another order give the same checkout`() {
            let other = Rule.Checkout(
                repository: .init(owner: "rule-codes", name: "rule"),
                dependencies: ["cardinal", "json"],
                targets: ["Rule Command", "Rule Checkout"],
                kinds: [.source, .test]
            )
            #expect(other == Self.checkout)
            #expect(Self.checkout.dependencies == ["cardinal", "json"])
            #expect(Self.checkout.kinds == [.source, .test])
        }

        @Test func `the query form names each fact once, percent-encoded`() {
            #expect(
                Self.checkout.query
                    == "repository=rule-codes/rule&dependency=cardinal&dependency=json"
                    + "&target=Rule%20Checkout&target=Rule%20Command&kind=source&kind=test"
            )
        }

        @Test func `the query form reads back as the same checkout`() throws {
            #expect(try Rule.Checkout(query: Self.checkout.query) == Self.checkout)
            let odd = Rule.Checkout(repository: .init(owner: "a", name: "b"), targets: ["x&y=z+ü%"])
            #expect(try Rule.Checkout(query: odd.query) == odd)
        }

        @Test func `the folder of a nested package is stated, and the package at the top states none`() throws {
            let nested = Rule.Checkout(repository: .init(owner: "a", name: "b"), folder: "b-app", targets: ["B App"])
            #expect(nested.query == "repository=a/b&folder=b-app&target=B%20App")
            #expect(try Rule.Checkout(query: nested.query) == nested)
            let top = Rule.Checkout(repository: .init(owner: "a", name: "b"))
            #expect(top.folder == nil)
            #expect(top.query == "repository=a/b")
            #expect(try Rule.Checkout(query: "repository=a/b&folder=") == top)
            #expect(try Rule.Checkout(query: "repository=a/b&folder=.") == top)
        }

        @Test func `a query in another order, with a plus for a space, reads as the same checkout`() throws {
            let read = try Rule.Checkout(
                query: "kind=test&target=Rule+Command&kind=source&repository=rule-codes%2Frule"
                    + "&target=Rule%20Checkout&dependency=json&dependency=cardinal"
            )
            #expect(read == Self.checkout)
        }

        @Test func `a query with no repository, an unknown field or a wrong kind is refused`() {
            #expect(throws: Rule.Error.self) { try Rule.Checkout(query: "target=x") }
            #expect(throws: Rule.Error.self) { try Rule.Checkout(query: "repository=a/b&class=product") }
            #expect(throws: Rule.Error.self) { try Rule.Checkout(query: "repository=a/b&kind=readme") }
            #expect(throws: Rule.Error.self) { try Rule.Checkout(query: "repository=a/b&repository=c/d") }
            #expect(throws: Rule.Error.self) { try Rule.Checkout(query: "repository=a/b&target=%G0") }
            #expect(throws: Rule.Error.self) { try Rule.Checkout(query: "repository=a/b&folder=c&folder=d") }
            #expect(throws: Rule.Error.self) { try Rule.Checkout(query: "repository=a/b&folder=..%2Fc") }
            #expect(throws: Rule.Error.self) { try Rule.Checkout(query: "repository=a/b&folder=&folder=d") }
        }
    }
}
