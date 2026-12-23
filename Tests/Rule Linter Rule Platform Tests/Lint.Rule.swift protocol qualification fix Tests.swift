#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Lint_Rule_Testing
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Platform

    extension `Lint.Rule Tests` {
        @Suite
        struct `swift protocol qualification fix Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`swift protocol qualification fix Tests` {
        static func fixed(_ source: String, file: String = "test.swift") -> String? {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`swift protocol qualification`.rewritten(parsed)
        }

        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`swift protocol qualification`.observe(parsed, .warning).findings
        }

        static func roundTrips(
            _ source: String,
            sourceLocation: Testing.SourceLocation = #_sourceLocation
        ) {
            #expect(
                !findings(in: source).isEmpty,
                "fixture must fire before it can round-trip",
                sourceLocation: sourceLocation
            )
            guard let output = fixed(source) else {
                Issue.record("expected a rewrite", sourceLocation: sourceLocation)
                return
            }
            #expect(
                !Parser.parse(source: output).hasError,
                "rewrite must parse: \(output)",
                sourceLocation: sourceLocation
            )
            #expect(
                findings(in: output).isEmpty,
                "rewrite must re-lint clean: \(output)",
                sourceLocation: sourceLocation
            )
        }
    }

    extension `Lint.Rule Tests`.`swift protocol qualification fix Tests`.Unit {
        @Test
        func `a generic parameter constraint is qualified`() {
            let source = """
                func op<E: Error>(_ error: E) {}
                """
            `Lint.Rule Tests`.`swift protocol qualification fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`swift protocol qualification fix Tests`.fixed(source)
            #expect(output?.contains("<E: Swift.Error>") == true)
        }

        @Test
        func `an opaque parameter constraint is qualified with its generic argument`() {
            let source = """
                func op(_ bytes: some Sequence<UInt8>) {}
                """
            `Lint.Rule Tests`.`swift protocol qualification fix Tests`.roundTrips(source)
            #expect(
                `Lint.Rule Tests`.`swift protocol qualification fix Tests`
                    .fixed(source)?.contains("some Swift.Sequence<UInt8>") == true
            )
        }

        @Test
        func `an inherited type is qualified`() {
            let source = """
                struct Bag: Collection {}
                """
            `Lint.Rule Tests`.`swift protocol qualification fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`swift protocol qualification fix Tests`.fixed(source)
            #expect(output?.contains(": Swift.Collection") == true)
        }

        @Test
        func `a where-clause conformance requirement is qualified`() {
            let source = """
                func op<T>(_ value: T) where T: Sequence {}
                """
            `Lint.Rule Tests`.`swift protocol qualification fix Tests`.roundTrips(source)
        }

        @Test
        func `every leaf of a composition is qualified`() {
            let source = """
                func op<T: Sequence & Collection>(_ value: T) {}
                """
            `Lint.Rule Tests`.`swift protocol qualification fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`swift protocol qualification fix Tests`.fixed(source)
            #expect(output?.contains("Swift.Sequence & Swift.Collection") == true)
        }

        @Test
        func `surrounding text is preserved verbatim`() {
            let source = """
                /// Doc comment.
                public func op<E: Error>(_ error: E) -> Swift.Bool {
                    return true
                }
                """
            let output = `Lint.Rule Tests`.`swift protocol qualification fix Tests`.fixed(source)
            #expect(output?.contains("/// Doc comment.\n") == true)
            #expect(output?.contains("    return true\n") == true)
        }
    }

    extension `Lint.Rule Tests`.`swift protocol qualification fix Tests`.`Edge Case` {
        @Test
        func `an already-qualified reference is not rewritten`() {
            let source = """
                func op<E: Swift.Error>(_ error: E) {}
                """
            #expect(`Lint.Rule Tests`.`swift protocol qualification fix Tests`.findings(in: source).isEmpty)
            #expect(`Lint.Rule Tests`.`swift protocol qualification fix Tests`.fixed(source) == nil)
        }

        @Test
        func `an extension on a stdlib type keeps the exemption`() {
            let source = """
                extension Array {
                    func op<E: Error>(_ error: E) {}
                }
                """
            #expect(`Lint.Rule Tests`.`swift protocol qualification fix Tests`.findings(in: source).isEmpty)
            #expect(`Lint.Rule Tests`.`swift protocol qualification fix Tests`.fixed(source) == nil)
        }
    }

    extension `Lint.Rule Tests`.`swift protocol qualification fix Tests`.`Edge Case` {
        static func declines(
            _ source: String,
            sourceLocation: Testing.SourceLocation = #_sourceLocation
        ) {
            #expect(
                !`Lint.Rule Tests`.`swift protocol qualification fix Tests`.findings(in: source).isEmpty,
                sourceLocation: sourceLocation
            )
            #expect(
                `Lint.Rule Tests`.`swift protocol qualification fix Tests`.fixed(source) == nil,
                sourceLocation: sourceLocation
            )
        }

        @Test
        func `a file declaring its own Error protocol is not rewritten`() {
            Self.declines(
                """
                protocol Error {
                    var code: Int { get }
                }
                struct Boom: Error { var code: Int { 7 } }
                func handle(_ e: any Error) -> Int { e.code }
                """
            )
        }

        @Test
        func `a file aliasing Error to a constrained existential is not rewritten`() {
            Self.declines(
                """
                typealias Error = Swift.Error & Sendable
                struct E2: Error {}
                func log(_ e: any Error) { _ = e }
                """
            )
        }

        @Test
        func `a nested Error typealias suppresses the fix file-wide`() {
            Self.declines(
                """
                enum Namespace {
                    typealias Error = CustomStringConvertible
                }
                extension Namespace {
                    static func describe(_ e: any Error) -> String { e.description }
                }
                """
            )
        }

        @Test
        func `a file declaring its own Sequence type is not rewritten`() {
            Self.declines(
                """
                struct Sequence {}
                func op<T: Sequence>(_ value: T) {}
                """
            )
        }

        @Test
        func `an associated type named Collection suppresses the fix`() {
            Self.declines(
                """
                protocol Store {
                    associatedtype Collection
                }
                func op<T: Collection>(_ value: T) {}
                """
            )
        }

        @Test
        func `a generic parameter named Error suppresses the fix`() {
            Self.declines(
                """
                struct Box<Error> {
                    let value: Error
                }
                func op(_ e: any Error) {}
                """
            )
        }

        @Test
        func `an unshadowed name is still qualified in a shadowing file`() {
            let source = """
                protocol Error {}
                func op<T: Sequence>(_ value: T) {}
                func handle(_ e: any Error) {}
                """
            let output = `Lint.Rule Tests`.`swift protocol qualification fix Tests`.fixed(source)
            #expect(output?.contains("<T: Swift.Sequence>") == true)
            #expect(output?.contains("any Error") == true)
            #expect(output?.contains("Swift.Error") == false)
        }
    }
#endif
