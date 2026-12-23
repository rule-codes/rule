#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Throws

    extension `Lint.Rule Tests` {
        @Suite
        struct `untyped throws Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`untyped throws Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`untyped throws`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`untyped throws Tests`.Unit {
        @Test
        func `bare throws is flagged`() {
            let source = "func f() throws -> Int { 0 }"
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "untyped throws")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `async throws is flagged`() {
            let source = "func f() async throws -> Int { 0 }"
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `throws inside protocol declaration is flagged`() {
            let source = """
                protocol P {
                    func f() throws -> Int
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `multiple untyped throws are all flagged`() {
            let source = """
                func a() throws {}
                func b() throws -> Int { 0 }
                func c() async throws -> String { "" }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 3)
        }

        @Test
        func `a stated existential do is not flagged and a bare do throws is`() {
            let stated = "func f() { do throws(any Swift.Error) { try x() } catch {} }"
            #expect(`Lint.Rule Tests`.`untyped throws Tests`.findings(in: stated).isEmpty)
            let bare = "func f() { do throws { try x() } catch {} }"
            #expect(`Lint.Rule Tests`.`untyped throws Tests`.findings(in: bare).count == 1)
        }

        @Test
        func `init throws is flagged`() {
            let source = """
                struct S {
                    init() throws {}
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `closure type with bare throws is flagged`() {
            let source = "let f: () throws -> Int = { 0 }"
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`untyped throws Tests`.`Edge Case` {
        @Test
        func `a throws clause of any Error is flagged like bare throws`() {
            let source = """
                func f() throws(any Error) -> Int { 0 }
                func g() throws(any Swift.Error) {}
                func h() throws(any LocalizedError) {}
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 2)
            #expect(findings.allSatisfy { $0.identifier == "untyped throws" })
        }

        @Test
        func `a throws clause of any Error in an Encodable witness is NOT flagged`() {
            let source = "extension V: Encodable { func encode(to encoder: any Encoder) throws(any Error) {} }"
            #expect(`Lint.Rule Tests`.`untyped throws Tests`.findings(in: source).isEmpty)
        }

        @Test
        func `throws(SomeError) is NOT flagged`() {
            let source = """
                struct E: Swift.Error {}
                func f() throws(E) -> Int { 0 }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `non-throwing function is NOT flagged`() {
            let source = "func f() -> Int { 0 }"
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `rethrows is NOT flagged`() {
            let source = "func map<T>(_ f: () throws -> T) rethrows -> T { try f() }"
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `throws keyword in a string literal is NOT flagged`() {
            let source = "let s = \"func f() throws -> Int\""
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `empty file produces no findings`() {
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: "")
            #expect(findings.isEmpty)
        }

        @Test
        func `extension method with throws is flagged`() {
            let source = """
                extension Int {
                    func compute() throws -> Int { self }
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `provideScope in a TestScoping conformance is NOT flagged`() {
            let source = """
                extension Foo: Testing.TestScoping {
                    public func provideScope(
                        for test: Testing.Test,
                        testCase: Testing.Test.Case?,
                        performing function: @Sendable () async throws -> Void
                    ) async throws {
                        try await function()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `provideScope in a multi-conformance (SuiteTrait, TestScoping) is NOT flagged`() {
            let source = """
                extension Foo: Testing.SuiteTrait, Testing.TestScoping {
                    public func provideScope(performing function: @Sendable () async -> Void) async throws {
                        await function()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `provideScope outside a TestScoping conformance IS flagged`() {
            let source = """
                extension Foo {
                    func provideScope() async throws {}
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `differently-named method in a TestScoping conformance IS flagged`() {
            let source = """
                extension Foo: Testing.TestScoping {
                    func somethingElse() throws {}
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `untyped throws in a provideScope body is still flagged`() {
            let source = """
                extension Foo: Testing.TestScoping {
                    public func provideScope(performing function: @Sendable () async -> Void) async throws {
                        func helper() throws {}
                        try helper()
                        await function()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `encode(to:) in an Encodable conformance is NOT flagged`() {
            let source = """
                extension Foo: Encodable {
                    public func encode(to encoder: any Encoder) throws {
                        var container = encoder.singleValueContainer()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `init(from:) in a Decodable conformance is NOT flagged`() {
            let source = """
                extension Foo: Decodable {
                    public init(from decoder: any Decoder) throws {
                        let container = try decoder.singleValueContainer()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Codable witnesses in a bare extension are NOT flagged`() {
            let source = """
                extension Foo {
                    public init(from decoder: any Decoder) throws {
                        let container = try decoder.singleValueContainer()
                    }
                    public func encode(to encoder: any Encoder) throws {
                        var container = encoder.singleValueContainer()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Codable witnesses in a composed Codable conformance are NOT flagged`() {
            let source = """
                extension Foo: Codable {
                    public init(from decoder: any Decoder) throws {}
                    public func encode(to encoder: any Encoder) throws {}
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `untyped throws in an encode(to:) body is still flagged`() {
            let source = """
                extension Foo {
                    public func encode(to encoder: any Encoder) throws {
                        func helper() throws {}
                        try helper()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `untyped throws in an init(from:) body is still flagged`() {
            let source = """
                extension Foo {
                    public init(from decoder: any Decoder) throws {
                        func helper() throws {}
                        try helper()
                        self.init()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `a non-witness init(from:) with a non-Decoder parameter IS flagged`() {
            let source = """
                extension Foo {
                    public init(from text: String) throws {}
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `a non-witness encode with no parameter IS flagged`() {
            let source = """
                extension Foo {
                    public func encode() throws {}
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`untyped throws Tests`.`Edge Case` {
        @Test
        func `untyped throws on a Test function is NOT flagged`() {
            let source = """
                @Suite struct `Widget Tests` {
                    @Test
                    func `round-trips`() async throws {
                        try await run()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `untyped throws on a Suite-member helper is NOT flagged`() {
            let source = """
                @Suite(.serialized) enum Tests {
                    static func makeServer() async throws -> Server {
                        try await Server()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `untyped throws in extension of same-file Suite type is NOT flagged`() {
            let source = """
                extension Sockets.TCP.Listener {
                    @Suite(.serialized)
                    enum Tests {}
                }

                extension Sockets.TCP.Listener.Tests {
                    static func makeServer() async throws -> Server {
                        try await Server()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `untyped throws on a plain function is still flagged after III-c`() {
            let source = """
                private func serverSideEcho(listener: Listener) async throws -> [UInt8] {
                    try await listener.echo()
                }
                """
            let findings = `Lint.Rule Tests`.`untyped throws Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`untyped throws Tests`.`Edge Case` {
        @Test
        func `a helper in a test target is not flagged and one in a test support library is`() {
            let source = "func withDatabase(_ body: (Database) throws -> Void) throws {}"
            #expect(`Lint.Rule Tests`.`untyped throws Tests`.findings(in: source, file: "Tests/X Tests/Support.swift").isEmpty)
            #expect(`Lint.Rule Tests`.`untyped throws Tests`.findings(in: source, file: "Sources/X Test Support/Support.swift").count == 2)
        }
    }
#endif
