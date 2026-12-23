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
        struct `phantom generic error in typed throws Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`phantom generic error in typed throws Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`phantom generic error in typed throws`.observe(parsed, .warning).findings
        }

        enum Detector: Swift::String {
            case declarationSite
            case useSite
        }

        static func detectors(in source: Swift::String) -> [Detector] {
            findings(in: source).map { record in
                record.message.contains("never uses its parameter") ? .declarationSite : .useSite
            }
        }
    }

    extension `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.Unit {
        @Test
        func `phantom Error nested in generic struct is flagged`() {
            let source = """
                public struct Parse<Input> {
                    public enum Error: Swift.Error {
                        case expectedPeriod
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "phantom generic error in typed throws")
                #expect(findings[0].severity == .warning)
            }
            #expect(
                `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.detectors(in: source)
                    == [.declarationSite]
            )
        }

        @Test
        func `phantom Error in extension of same-file generic type is flagged`() {
            let source = """
                public struct Parse<Input> {}
                extension Parse {
                    public enum Error: Swift.Error {
                        case emptySegment
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(
                `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.detectors(in: source) == [
                    .declarationSite
                ]
            )
        }

        @Test
        func `typealias Failure naming a generic-argument-bearing Error is flagged`() {
            let source = """
                extension RFC_9110.Parse {
                    public struct Token<Input: Collection.Slice.`Protocol`>: Sendable {}
                }
                extension RFC_9110.Parse.Token: Parsing {
                    public typealias Failure = RFC_9110.Parse.Token<Input>.Error
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(
                `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.detectors(in: source) == [
                    .useSite
                ]
            )
        }

        @Test
        func `use site whose generic type is declared in ANOTHER file is NOT detected`() {
            let source = """
                extension RFC_9110.Parse.Token: Parsing {
                    public typealias Failure = RFC_9110.Parse.Token<Input>.Error
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `throws clause naming a generic-argument-bearing Error is flagged`() {
            let source = "func op<Input>() throws(Parse<Input>.Error) {}"
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(
                `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.detectors(in: source) == [
                    .useSite
                ]
            )
        }

        @Test
        func `transitively phantom case is flagged`() {
            let source = """
                public struct Parse<Input> {
                    public enum Error: Swift.Error {
                        case dateTimeError(DateTime.Parse<Input>.Error)
                        case expectedSlash
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(
                `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.detectors(in: source) == [
                    .declarationSite
                ]
            )
        }

        @Test
        func `Failure-named phantom enum is flagged`() {
            let source = """
                public struct Parse<Input> {
                    public enum Failure: Swift.Error {
                        case bad
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(
                `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.detectors(in: source) == [
                    .declarationSite
                ]
            )
        }
    }

    extension `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.`Edge Case` {
        @Test
        func `genuinely generic Error using the parameter is NOT flagged`() {
            let source = """
                public struct Parse<Input> {
                    public enum Error: Swift.Error {
                        case unexpected(Input)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Error nested in a NON-generic type is NOT flagged`() {
            let source = """
                public struct Parse {
                    public enum Error: Swift.Error {
                        case expectedPeriod
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `caseless namespace enum in a generic type is NOT flagged`() {
            let source = """
                public struct Parser<Input> {
                    public enum Error {}
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `enum with its own generic parameter is NOT flagged`() {
            let source = """
                public struct Parse<Input> {
                    public enum Error<T>: Swift.Error {
                        case bad(T)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `non-error nested enum is NOT flagged`() {
            let source = """
                public struct Lexer<Input> {
                    internal enum State {
                        case initial
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `non-generic Error path in a throws clause is NOT flagged`() {
            let source = "func op() throws(Parse.Error) {}"
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension of a generic type NOT declared in this file is not resolvable`() {
            let source = """
                extension Some.Other.Parse {
                    public enum Error: Swift.Error {
                        case bad
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `concrete generic argument at a use site is NOT flagged`() {
            let source = """
                extension W3C_XML {
                    public struct Parser<Input>: ~Copyable {}
                    public static func fragment(_ string: String) throws(Parser<ArraySlice<Byte>>.Error) -> Element {
                        fatalError()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `both detectors on one type report once, not twice`() {
            let source = """
                public struct Parse<Input> {
                    public enum Error: Swift.Error {
                        case expectedPeriod
                    }
                }
                extension Parse {
                    public typealias Failure = Parse<Input>.Error
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(
                `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.detectors(in: source)
                    == [.declarationSite]
            )
        }
    }

    extension `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.Integration {
        @Test
        func `swift-rfc-7519 pre-fix shape is flagged`() {
            let source = """
                extension RFC_7519.JWT {
                    public struct Parse<Input: Collection.Slice.`Protocol`>: Sendable {}
                }
                extension RFC_7519.JWT.Parse {
                    public enum Error: Swift.Error, Sendable, Equatable {
                        case expectedPeriod
                        case emptySegment
                    }
                }
                extension RFC_7519.JWT.Parse: Parsing {
                    public typealias Failure = RFC_7519.JWT.Parse<Input>.Error
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(
                `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.detectors(in: source) == [
                    .declarationSite
                ]
            )
        }

        @Test
        func `swift-rfc-7519 post-fix shape is NOT flagged`() {
            let source = """
                public enum __JWTParserError: Swift.Error, Sendable, Equatable {
                    case expectedPeriod
                    case emptySegment
                }
                extension RFC_7519.JWT.Parse {
                    public typealias Error = __JWTParserError
                }
                extension RFC_7519.JWT.Parse: Parsing {
                    public typealias Failure = __JWTParserError
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `swift-iso-8601 split-file pre-fix shape is flagged at the use site`() {
            let source = """
                extension ISO_8601.DateTime {
                    public struct Parse<Input>: Sendable {}
                }
                extension ISO_8601.DateTime.Parse: Parsing {
                    public typealias Failure = ISO_8601.DateTime.Parse<Input>.Error
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(
                `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.detectors(in: source) == [
                    .useSite
                ]
            )
        }

        @Test
        func `swift-iso-8601 post-fix shape is NOT flagged`() {
            let source = """
                extension ISO_8601.DateTime {
                    public struct Parser<Input>: Sendable {}
                }
                extension ISO_8601.DateTime.Parser: Parsing {
                    public typealias Failure = __DateTimeParserError
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `swift-w3c-xml pre-fix shape with BARE throws is flagged`() {
            let source = """
                extension W3C_XML {
                    public struct Lexer<Input>: ~Copyable {
                        public enum Error: Swift.Error, Sendable, Hashable {
                            case invalidCharacter
                            case unexpectedEndOfInput
                        }
                        public mutating func next() throws(Error) -> W3C_XML.Token? { nil }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(
                `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.detectors(in: source) == [
                    .declarationSite
                ]
            )
        }

        @Test
        func `swift-w3c-xml post-fix shape is NOT flagged`() {
            let source = """
                public enum __W3CXMLLexerError: Swift.Error, Sendable, Hashable {
                    case invalidCharacter
                }
                extension W3C_XML {
                    public struct Lexer<Input>: ~Copyable {
                        public typealias Error = __W3CXMLLexerError
                        public mutating func next() throws(Error) -> W3C_XML.Token? { nil }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Digit fixture pre-fix shape is flagged`() {
            let source = """
                struct Digit<Input: Collection.Slice.`Protocol`>: Sendable {
                    enum Error: Swift.Error, Sendable, Equatable {
                        case expectedDigit
                    }
                }
                extension Digit: Parsing {
                    typealias Failure = Digit<Input>.Error
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(
                `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.detectors(in: source) == [
                    .declarationSite
                ]
            )
        }

        @Test
        func `Digit fixture post-fix shape is NOT flagged`() {
            let source = """
                enum __DigitError: Swift.Error, Sendable, Equatable {
                    case expectedDigit
                }
                struct Digit<Input: Collection.Slice.`Protocol`>: Sendable {}
                extension Digit { typealias Error = __DigitError }
                extension Digit: Parsing {
                    typealias Failure = Digit<Input>.Error
                }
                """
            let findings = `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(
                `Lint.Rule Tests`.`phantom generic error in typed throws Tests`.detectors(in: source) == [
                    .useSite
                ]
            )
        }
    }
#endif
