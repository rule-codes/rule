#if Command
    import Rule
    import Rule_Required
    import Testing

    @Suite struct `Rule.Required.Suite Tests` {
        @Test func `a function generic over a protocol that gives a verdict is a law suite of that protocol`() {
            let hashing = "static Conformance.Hashing.violation<A where A: Swift.Hashable>(groups: [[A]]) -> Swift.String?"
            #expect(Rule.Required.Suite(demangled: hashing)?.constraints == ["Swift.Hashable"])
            let answers = "static (extension in Router):HTTP.Law.answers<A where A: Router.HTTP.Operation>(A.Type, (A) -> ()) async -> Swift.Bool"
            #expect(Rule.Required.Suite(demangled: answers)?.constraints == ["Router.HTTP.Operation"])
            let breaking = "static Conformance.Comparison.violation<A where A: Swift.Comparable>(ascending: [A]) -> Conformance.Conformance.Violation?"
            #expect(Rule.Required.Suite(demangled: breaking)?.constraints == ["Swift.Comparable"])
        }

        @Test func `equality beside another protocol only compares the answers`() {
            let raw = "static Conformance.Representation.violation<A where A: Swift.Equatable, A: Swift.RawRepresentable>(pairs: [(A, A.RawValue)]) -> Swift.String?"
            #expect(Rule.Required.Suite(demangled: raw)?.constraints == ["Swift.RawRepresentable"])
        }

        @Test func `a function that gives a value, or is not generic itself, is no law suite`() {
            #expect(Rule.Required.Suite(demangled: "static Kit.Coder.decode<A where A: Swift.Decodable>(A.Type) -> A") == nil)
            #expect(Rule.Required.Suite(demangled: "static (extension in Laws):Either.Either< where A: Swift.Equatable>.Laws.fold(Either.Either<A, B>) -> Swift.Bool") == nil)
            #expect(Rule.Required.Suite(demangled: "static Either.Either.Laws.map<A1 where A1: Swift.Equatable>(Either.Either<A, B>, right: (B) -> A1) -> Swift.Bool") == nil)
            #expect(Rule.Required.Suite(demangled: "Kit.isEven(Swift.Int) -> Swift.Bool") == nil)
        }
    }
#endif
