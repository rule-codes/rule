#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Idiom

    extension `Lint.Rule Tests` {
        @Suite
        struct `existential parameter Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`existential parameter Tests` {
        static func findings(
            _ source: Swift::String,
            file: Swift::String = "Sources/Fixture/Fixture.swift"
        ) -> [Diagnostic.Record] {
            Lint.Rule.`existential parameter`
                .observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning)
                .findings
        }
    }

    extension `Lint.Rule Tests`.`existential parameter Tests`.Unit {
        @Test
        func `existential parameters are flagged`() {
            let findings = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                """
                func render(_ view: any View, into sink: [any Sink], fallback: (any View)?) {}
                init(source: any Source) {}
                subscript(key: any Hashable) -> Int { 0 }
                """
            )
            #expect(findings.count == 5)
            #expect(findings[0].message.hasPrefix("[existential parameter] [SOURCE-EXISTENTIAL-PARAMETER]:"))
        }

        @Test
        func `generic and opaque parameters are clean`() {
            let findings = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                "func render<V: View>(_ view: V, other: some View) {}"
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`existential parameter Tests`.`Edge Case` {
        @Test
        func `any Error is admitted`() {
            let findings = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                "func report(_ error: any Error, other: any Swift.Error) {}"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `closure parameter types are left to the closure`() {
            let findings = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                "func each(_ body: (any View) -> Void) {}"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `tests are out of scope`() {
            let findings = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                "func render(_ view: any View) {}",
                file: "Tests/Fixture Tests/Fixture Tests.swift"
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`existential parameter Tests`.Integration {
        @Test
        func `stored existential properties are not parameters`() {
            let findings = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                "struct Box { let value: any View }",
                file: "/workspace/swift-fixture/Sources/Fixture/Box.swift"
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`existential parameter Tests`.`Edge Case` {
        @Test
        func `Codable requirement witnesses are admitted`() {
            let findings = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                """
                extension Box: Encodable {
                  public func encode(to encoder: any Encoder) throws(any Error) {}
                }
                extension Box: Decodable {
                  public init(from decoder: any Swift.Decoder) throws(any Error) {}
                }
                """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `Encoder and Decoder outside the Codable witnesses are still flagged`() {
            let findings = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                """
                func log(_ encoder: any Encoder) {}
                func encode(to sink: any Sink) {}
                func encode(to encoder: any Encoder, options: Int) {}
                init(decoder: any Decoder) {}
                init(from source: any Source) {}
                static func make(from decoder: any Decoder) {}
                """
            )
            #expect(findings.count == 6)
        }

        @Test
        func `witness shapes are flagged without a Codable conformance on the type`() {
            let findings = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                """
                extension Box {
                  func encode(to encoder: any Encoder) throws {}
                }
                extension Box: Hashable {
                  init(from decoder: any Decoder) throws {}
                }
                extension Box: Encodable {
                  init(from decoder: any Decoder) throws {}
                }
                func encode(to encoder: any Encoder) {}
                """
            )
            #expect(findings.count == 3)
        }

        @Test
        func `nested CodingKeys do not hide the enclosing conformance`() {
            let findings = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                """
                extension Box: Swift.Codable {
                  private enum CodingKeys: String, CodingKey { case value }
                  public init(from decoder: any Swift.Decoder) throws {}
                  public func encode(to encoder: any Swift.Encoder) throws {}
                }
                """
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`existential parameter Tests`.`Edge Case` {
        @Test
        func `a collection of existentials names the heterogeneous alternatives`() {
            let findings = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                """
                func render(_ view: any View, fallback: (any View)?, into sinks: [any Sink]) {}
                """
            )
            #expect(findings.count == 3)
            #expect(findings[0].message.contains("take `some P`"))
            #expect(findings[1].message.contains("take `some P`"))
            #expect(findings[2].message.contains("parameter pack"))
        }
    }

    extension `Lint.Rule Tests`.`existential parameter Tests`.`Edge Case` {
        @Test
        func `Sendable key path existentials are admitted`() {
            let findings = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                """
                init(_ keyPath: any WritableKeyPath<Root, Bool> & Sendable) {}
                func read(_ keyPath: any Swift.KeyPath<Root, Int> & Swift.Sendable) {}
                func write(_ keyPath: (any ReferenceWritableKeyPath<Root, Int> & Sendable)?) {}
                """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `key path existentials without Sendable are still flagged`() {
            let findings = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                """
                init(_ keyPath: any WritableKeyPath<Root, Bool>) {}
                func read(_ value: any View & Sendable) {}
                """
            )
            #expect(findings.count == 2)
        }
    }

    extension `Lint.Rule Tests`.`existential parameter Tests`.`Edge Case` {
        @Test
        func `a pack pinned to one type is admitted, every other pack is flagged`() {
            let admitted = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                """
                init<each Value>(_ parts: repeat any SQL.Loading<Record, each Value>) {}
                func render<each Value>(_ parts: repeat any Loading<Record, [each Value]>) {}
                """
            )
            #expect(admitted.isEmpty)
            let flagged = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                """
                func a<each Value>(_ parts: repeat any Loading<each Value>) {}
                func b<each Value>(_ parts: repeat (any View, each Value)) {}
                func c(_ part: any Loading<Record, Value>) {}
                func d<each Value>(_ parts: repeat [any Loading<Record, each Value>]) {}
                """
            )
            #expect(flagged.count == 4)
        }

        @Test
        func `the default visit of a markup visitor is a witness`() {
            let witness = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                """
                struct Converter: MarkupVisitor {}
                extension Converter {
                    mutating func defaultVisit(_ markup: any Markup) -> Result { .init() }
                }
                """
            )
            #expect(witness.isEmpty)
            let other = `Lint.Rule Tests`.`existential parameter Tests`.findings(
                """
                struct Converter {}
                extension Converter {
                    mutating func defaultVisit(_ markup: any Markup) -> Result { .init() }
                    func render(_ markup: any Markup) {}
                }
                """
            )
            #expect(other.count == 2)
        }
    }
#endif
