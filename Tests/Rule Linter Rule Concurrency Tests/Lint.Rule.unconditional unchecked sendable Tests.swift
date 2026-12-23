#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Concurrency

    extension `Lint.Rule Tests` {
        @Suite struct `unconditional unchecked sendable Tests` {
            static func findings(_ source: Swift::String, files: [Swift::String: Swift::String] = [:]) -> Swift::Int {
                `Lint.Rule Tests`.findings(Lint.Rule.`unconditional unchecked sendable`, source, files: files)
            }

            @Test func `a stored parameter without a Sendable condition is a finding`() {
                #expect(Self.findings("struct Box<T>: @unchecked Sendable { var value: T }") == 1)
                #expect(Self.findings("final class Iterator<Element>: @unchecked Sendable { var buffer: [Element] }") == 1)
                #expect(Self.findings("struct Box<T> { var value: T }\nextension Box: @unchecked Sendable {}") == 1)
                #expect(Self.findings("enum Slot<Value>: @unchecked Sendable { case filled(Value) }") == 1)
                #expect(Self.findings("struct Pair<A: Sendable, B>: @unchecked Sendable { let a: A; let b: B }") == 1)
            }

            @Test func `a stored package protocol that is not Sendable is a finding`() {
                #expect(Self.findings("protocol View { func render() }\nstruct AnyView: @unchecked Sendable { let base: any View }") == 1)
                #expect(
                    Self.findings("protocol View: Sendable { func render() }\nstruct AnyView: @unchecked Sendable { let base: any View }") == 0
                )
                #expect(
                    Self.findings("protocol View { func render() }\nstruct AnyView: @unchecked Sendable { let base: any View & Sendable }") == 0
                )
                #expect(Self.findings("struct AnyView: @unchecked Sendable { let base: any Unknown }") == 0)
            }

            @Test func `a Sendable condition, an unstored parameter and an unknown type are not`() {
                #expect(Self.findings("struct Box<T: Sendable>: @unchecked Sendable { var value: T }") == 0)
                #expect(Self.findings("struct Box<T>: @unchecked Sendable where T: Sendable { var value: T }") == 0)
                #expect(Self.findings("struct Box<T> { var value: T }\nextension Box: @unchecked Sendable where T: Sendable {}") == 0)
                #expect(Self.findings("struct Tag<T>: @unchecked Sendable { let id: Int }") == 0)
                #expect(Self.findings("struct Box<T>: @unchecked Sendable { var value: T { fatalError() } }") == 0)
                #expect(Self.findings("extension Elsewhere: @unchecked Sendable {}") == 0)
                #expect(Self.findings("struct Box<T>: Sendable { var value: T }") == 0)
            }

            @Test func `the rule's controls hold`() {
                for outcome in Lint.Rule.`unconditional unchecked sendable`.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }
#endif
