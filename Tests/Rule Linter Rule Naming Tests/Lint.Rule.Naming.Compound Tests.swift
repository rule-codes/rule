#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite
        struct `compound identifier Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`compound identifier Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`compound identifier`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`compound identifier Tests`.Unit {
        @Test
        func `func openWrite is flagged`() {
            let source = "public func openWrite() {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "compound identifier")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `func walkFiles is flagged`() {
            let source = "public func walkFiles() {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `lone top-level var firstName is NOT flagged`() {
            let source = "public var firstName: String = \"\""
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `lone top-level let lastError is NOT flagged`() {
            let source = "public let lastError: Int = 0"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `multi-camel name parseManifestFile is flagged`() {
            let source = "public func parseManifestFile() {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `multiple offending decls are all flagged`() {
            let source = """
                public func openWrite() {}
                public func walkFiles() {}
                public func firstName() -> String { "" }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 3)
        }
    }

    extension `Lint.Rule Tests`.`compound identifier Tests`.`Edge Case` {
        @Test
        func `transferRepresentation witnessing Transferable is NOT flagged`() {
            let source = """
                extension Note: Transferable {
                    public static var transferRepresentation: some TransferRepresentation {
                        CodableRepresentation(contentType: .json)
                    }
                }
                """
            #expect(`Lint.Rule Tests`.`compound identifier Tests`.findings(in: source).isEmpty)
        }

        @Test
        func `transferRepresentation without a conformance is flagged`() {
            let source =
                "extension Note { public static var transferRepresentation: Int { 0 }; public static var transferSize: Int { 0 } }"
            #expect(`Lint.Rule Tests`.`compound identifier Tests`.findings(in: source).count == 2)
        }

        @Test
        func `func open is NOT flagged`() {
            let source = "func open() {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `boolean isEmpty is NOT flagged`() {
            let source = "var isEmpty: Bool = false"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `boolean hasValue is NOT flagged`() {
            let source = "var hasValue: Bool = false"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `boolean shouldRetry is NOT flagged`() {
            let source = "var shouldRetry: Bool = false"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `stdlib idiom rawValue is NOT flagged`() {
            let source = "var rawValue: Int = 0"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `stdlib idiom allSatisfy is NOT flagged`() {
            let source = "var allSatisfy: Bool = false"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `SE-0517 mutableSpan computed property is NOT flagged`() {
            let source = """
                extension Buffer {
                    public var mutableSpan: MutableSpan<Value> { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `SE-0517 span computed property is NOT flagged`() {
            let source = """
                extension Buffer {
                    public var span: Span<Value> { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `CustomStringConvertible description is NOT flagged`() {
            let source = """
                struct X: CustomStringConvertible {
                    var description: String { "x" }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `SE-0253 callAsFunction is NOT flagged`() {
            let source = """
                extension Adder {
                    public func callAsFunction(_ x: Int) -> Int { x + 1 }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `stdlib swapAt overload is NOT flagged`() {
            let source = """
                extension OutputSpan {
                    public mutating func swapAt(_ a: Ordinal, _ b: Ordinal) {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `stdlib storeBytes overload is NOT flagged`() {
            let source = """
                extension UnsafeMutableRawPointer {
                    public func storeBytes<T>(of value: T, at offset: Ordinal, as type: T.Type) {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `stdlib moveInitialize overload is NOT flagged`() {
            let source = """
                extension UnsafeMutablePointer {
                    public func moveInitialize(from source: Self, count: Cardinal) {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `stdlib quotientAndRemainder is NOT flagged`() {
            let source = """
                extension Ratio {
                    public func quotientAndRemainder(dividingBy other: Self) -> (Self, Self) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `package-scoped compound remains governed`() {
            let source = "package func walkFiles() {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `package-scoped variable remains governed`() {
            let source = "package struct Person { package var firstName: String; package var lastName: String }"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 2)
        }

        @Test
        func `function parameter labels are NOT flagged`() {
            let source = "func read(atOffset: Int) {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `single underscore name is NOT flagged`() {
            let source = "var _x: Int = 0"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `buildExpression inside @resultBuilder enum is NOT flagged`() {
            let source = """
                @resultBuilder
                public enum Builder {
                    public static func buildExpression(_ x: Int) -> [Int] { [x] }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `buildPartialBlock inside @resultBuilder enum is NOT flagged`() {
            let source = """
                @resultBuilder
                public enum Builder {
                    public static func buildPartialBlock(first: Int) -> [Int] { [first] }
                    public static func buildPartialBlock(accumulated: [Int], next: Int) -> [Int] {
                        accumulated + [next]
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `buildExpression in plain extension is NOT flagged (name-only relaxation)`() {
            let source = """
                public enum NotABuilder {
                    public static func buildExpression(_ x: Int) -> [Int] { [x] }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `buildExpression in cross-file extension on @resultBuilder type is NOT flagged`() {
            let source = """
                extension Builder where Element: Equatable {
                    public static func buildExpression(_ x: Int) -> [Int] { [x] }
                    public static func buildBlock(_ components: [Int]...) -> [Int] {
                        components.flatMap { $0 }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `non-protocol compound method inside @resultBuilder IS flagged`() {
            let source = """
                @resultBuilder
                public enum Builder {
                    public static func openWrite() {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `fileprivate compound func is NOT flagged`() {
            let source = "fileprivate func walkFiles() {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `private compound func is NOT flagged`() {
            let source = "private func walkFiles() {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `fileprivate compound var is NOT flagged`() {
            let source = "fileprivate var firstName: String = \"\""
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `private compound var is NOT flagged`() {
            let source = "private var firstName: String = \"\""
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `internal compound func is outside the consumer API scope`() {
            let source = "internal func walkFiles() {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `public compound func IS still flagged`() {
            let source = "public func walkFiles() {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `unannotated compound func defaults outside the consumer API scope`() {
            let source = "func walkFiles() {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `compound field of fileprivate struct is NOT flagged`() {
            let source = """
                fileprivate struct Header {
                    let destroyPayload: (Int) -> Void
                    let payloadOffset: Int
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `compound field of private struct is NOT flagged`() {
            let source = """
                private struct Header {
                    let destroyPayload: (Int) -> Void
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `compound method of fileprivate struct is NOT flagged`() {
            let source = """
                fileprivate struct Internal {
                    func walkFiles() {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `compound field of internal struct is outside the consumer API scope`() {
            let source = """
                internal struct Header {
                    let destroyPayload: (Int) -> Void
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `compound field of public struct IS still flagged`() {
            let source = """
                public struct Header {
                    public let destroyPayload: (Int) -> Void
                    public let destroyHeader: (Int) -> Void
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 2)
        }

        @Test
        func `compound member of private nested in public type is NOT flagged`() {
            let source = """
                public struct Outer {
                    private struct Inner {
                        let destroyPayload: (Int) -> Void
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `compound method in fileprivate extension is NOT flagged`() {
            let source = """
                fileprivate extension Existing {
                    func walkFiles() {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Ownership-Transfer-Erased-Outgoing-Header residual closes`() {
            let source = """
                extension Ownership.Transfer.Erased.Outgoing {
                    @safe
                    fileprivate struct Header {
                        let destroyPayload: (UnsafeMutableRawPointer, Int) -> Void
                        let payloadOffset: Int
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `SwiftSyntax visitPost override is required vocabulary`() {
            let source = """
                final class Visitor: SyntaxVisitor {
                    override func visitPost(_: SourceFileSyntax) {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `ordinary visitPost declaration remains governed`() {
            let source = "public func visitPost() {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `makeIterator inside Sequence conformance is exempt per RULE-EXEMPT-2`() {
            let source = """
                extension MyType: Sequence {
                    func makeIterator() -> MyIterator { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        // swiftlint:disable:next function_name_whitespace
        func
            `encodeAtomicRepresentation inside AtomicRepresentable conformance is exempt per RULE-EXEMPT-2`()
        {
            let source = """
                extension Tagged: AtomicRepresentable {
                    static func encodeAtomicRepresentation(_ value: consuming Self) -> AtomicRepresentation { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `makeIterator outside conformance context is still flagged`() {
            let source = """
                extension MyType {
                    public func makeIterator() -> MyIterator { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `nextSpan inside Sequence Iterator Protocol conformance is exempt per RULE-EXEMPT-2`() {
            let source = """
                public struct MyIterator: Sequence.Iterator.`Protocol` {
                    public mutating func nextSpan(maximumCount: Cardinal) -> Swift.Span<Element> { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `nextSpan outside any conformance context is still flagged`() {
            let source = """
                extension MyType {
                    public mutating func nextSpan(maximumCount: Int) -> [Int] { [] }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `underestimatedCount property is NOT flagged`() {
            let source = """
                extension Cyclic.Group.Static: Sequence {
                    public var underestimatedCount: Int { Self.modulus }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `removeAll(keepingCapacity:) is NOT flagged`() {
            let source = """
                extension MyArray {
                    public mutating func removeAll(keepingCapacity: Bool = false) {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `reserveCapacity is NOT flagged`() {
            let source = """
                extension MyArray {
                    public mutating func reserveCapacity(_ n: Index<Element>.Count) {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `withSpan is NOT flagged`() {
            let source = """
                extension MyArray {
                    public func withSpan<R: ~Copyable, E: Error>(_ body: (Span<Element>) throws(E) -> R) throws(E) -> R {
                        try body(span)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `withMutableSpan is NOT flagged`() {
            let source = """
                extension MyArray {
                    public mutating func withMutableSpan<R: ~Copyable, E: Error>(
                        _ body: (inout MutableSpan<Element>) throws(E) -> R
                    ) throws(E) -> R {
                        try body(&mutableSpan)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `withElement is NOT flagged`() {
            let source = """
                extension MyArray {
                    public func withElement<R: ~Copyable, E: Error>(
                        at index: Index<Element>, _ body: (borrowing Element) throws(E) -> R
                    ) throws(E) -> R {
                        try body(storage[index])
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `freeCapacity is NOT flagged`() {
            let source = """
                extension MyArray {
                    public var freeCapacity: Index<Element>.Count { capacity - count }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `narrative backticked test name with internal uppercase is NOT flagged`() {
            let source = """
                @Test
                func `construction from UInt`() {}
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `narrative backticked test name with embedded API reference is NOT flagged`() {
            let source = """
                @Test
                func `next emits objectStart and objectEnd for empty object`() {}
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `backticked keyword-conflict-escape function name is NOT flagged`() {
            let source = "func `default`() {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `backticked var with narrative name is NOT flagged`() {
            let source = "let `current Phase index`: Int = 0"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `redundant backtick on plain compound name is still exempt`() {
            let source = "func `openWrite`() {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `plain (un-escaped) compound name remains flagged after backtick exemption`() {
            let source = "public func openWrite() {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `nested function declaration inside function body is NOT flagged`() {
            let source = """
                func outer() {
                    func readTwice() {}
                    func forkAndReadBoth() {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `top-level compound function remains flagged after nested-function exemption`() {
            let source = "public func openWrite() {}"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `local compound binding inside a shorthand getter is NOT flagged`() {
            let source = """
                extension Buffer {
                    public var summary: String {
                        let byteCount = 0
                        return "\\(byteCount)"
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `nested function inside a shorthand getter is NOT flagged`() {
            let source = """
                extension Buffer {
                    public var value: Int {
                        func computeStuff() -> Int { 0 }
                        return computeStuff()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `local compound binding inside a shorthand subscript getter is NOT flagged`() {
            let source = """
                extension Buffer {
                    public subscript(index: Int) -> Int {
                        let rawIndex = index
                        return rawIndex
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`compound identifier Tests`.`Edge Case` {
        @Test
        func `conformance-gated property witness inside conforming extension is NOT flagged`() {
            let source = """
                extension Identity.OAuth.GitHub: Identity.OAuth.Provider {
                    public var displayName: String { "GitHub" }
                    public var requiresTokenStorage: Bool { false }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `conformance-gated property witness outside conformance context is still flagged`() {
            let source = """
                extension Widget {
                    public var displayName: String { "w" }
                    public var displayOrder: Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 2)
        }

        @Test
        func `name-only method witness in per-method extension file is NOT flagged`() {
            let source = """
                extension Identity.OAuth.GitHub {
                    public func exchangeCode(_ code: String, redirectURI: String) async throws -> Identity.OAuth.TokenResponse {
                        fatalError()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `requirement met by a member of an undeclared type is NOT flagged`() {
            let source = """
                package protocol Container {
                    var containerIdentifier: String? { get }
                    func accountStatus() async -> Int
                }

                extension CKContainer: Container {}
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `requirement met by a nested undeclared type is NOT flagged`() {
            let source = """
                package protocol Pending {
                    func pendingChanges() -> Int
                }

                package struct State {}

                extension CKSyncEngine.State: Pending {}
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `requirement the package itself gives an undeclared type is flagged`() {
            let source = """
                package protocol Engine {
                    func changeBatch() -> Int
                }

                extension CKSyncEngine: Engine {
                    package func changeBatch() -> Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `requirement met only by declared types is flagged`() {
            let source = """
                package protocol Engine {
                    func changeBatch() -> Int
                }

                package struct Mock: Engine {
                    package func changeBatch() -> Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `non-witness compound identifier is still flagged`() {
            let source = """
                extension Widget {
                    public func walkFiles() {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`compound identifier Tests`.`Edge Case` {
        @Test
        func `properties in an extension of a same-file private struct are NOT flagged`() {
            let source = """
                private struct BulkTrackJob {}

                extension BulkTrackJob {
                    struct Payload: Codable, Sendable {
                        let identityId: String
                        let statusId: String
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `methods in an extension of a same-file private struct are NOT flagged`() {
            let source = """
                private struct Job {}

                extension Job {
                    func openWrite() {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension of a same-file fileprivate enum is NOT flagged`() {
            let source = """
                fileprivate enum Namespace {}

                extension Namespace {
                    static func walkFiles() {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension of a nested member type whose root is private is NOT flagged`() {
            let source = """
                private struct Root {
                    struct Inner {}
                }

                extension Root.Inner {
                    func openWrite() {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension of a same-file internal struct is outside consumer API scope`() {
            let source = """
                struct Job {}

                extension Job {
                    func openWrite() {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension of a type not declared in this file is still flagged`() {
            let source = """
                private struct Other {}

                extension BulkTrackJob {
                    public func openWrite() {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`compound identifier Tests`.`Edge Case` {
        static let manifestSource = """
            // swift-tools-version: 6.3.3
            import PackageDescription

            extension String {
                public static let multipartFormCoding: Self = "MultipartFormCoding"
            }

            extension Target.Dependency {
                public static var multipartFormCoding: Self { .target(name: .multipartFormCoding) }
                public static var multipartHTMLFormCoder: Self {
                    .product(name: "HTML Form Coder Multipart", package: "swift-html-form-coder")
                }
            }
            """

        @Test
        func `bare Package swift filename is out of scan scope`() {
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(
                in: Self.manifestSource,
                file: "Package.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `nested Package swift path is out of scan scope`() {
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(
                in: Self.manifestSource,
                file: "Tests/Fixtures/Package.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `version-specific Package at swift manifest is out of scan scope`() {
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(
                in: Self.manifestSource,
                file: "Package@swift-6.3.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `the same manifest source in an ordinary file is still flagged`() {
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(
                in: Self.manifestSource,
                file: "Sources/Core/Names.swift"
            )
            #expect(findings.count == 2)
        }

        @Test
        func `PackageInfo swift is NOT treated as a manifest`() {
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(
                in: "public func openWrite() {}",
                file: "Sources/Core/PackageInfo.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `MyPackage swift is NOT treated as a manifest`() {
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(
                in: "public func openWrite() {}",
                file: "Sources/Core/MyPackage.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `a directory segment named Package swift does NOT gate the file`() {
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(
                in: "public func openWrite() {}",
                file: "Sources/Package.swift/Names.swift"
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`compound identifier Tests`.Unit {

        @Test
        func `compound Test function name is exempt`() {
            let source = """
                @Suite struct S {}
                extension S { @Test func deadBeefRoundTrip() {} }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `qualified Testing Test attribute is exempt`() {
            let source = """
                @Suite struct S {}
                extension S { @Testing.Test func deadBeefRoundTrip() {} }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `fixture property inside a Suite type is exempt`() {
            let source = """
                @Suite struct `Binary.Base Tests` {
                    static let hexAlphabet: [UInt8] = []
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `fixture in a bare extension of a same-file Suite type is exempt`() {
            let source = """
                extension Algebra.Law {
                    @Suite struct Test {
                        @Suite struct Unit {}
                    }
                }
                extension Algebra.Law.Test {
                    static var intSemigroup: Int { 0 }
                    static var intMonoid: Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `NEAR MISS plain helper beside a Suite in the same file still fires`() {
            let source = """
                @Suite struct `Binary.Base Tests` {}
                public struct Helper { public static func sampleBytes() -> Int { 0 } }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `NEAR MISS test-support library API in a Tests path still fires`() {
            let source = "public struct Support { public static func sampleBytes() -> Int { 0 } }"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(
                in: source,
                file: "Tests/Support/Binary Base Test Support/Support.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `NEAR MISS extension of a non-suite type in a suite file still fires`() {
            let source = """
                @Suite struct Unit {}
                extension SomeProductionType.Encoder {
                    public static func defaultAlphabet() -> Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `NEAR MISS resultBuilder member is not covered by the Suite exemption`() {
            let source = """
                @resultBuilder public struct B { public static func lastResult() -> Int { 0 } }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `NEAR MISS Suite-named type WITHOUT the attribute still fires`() {
            let source = """
                public struct Test { public static func intSemigroup() -> Int { 0 } }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `POSITIVE CONTROL bare filename with no directory component fires`() {
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(
                in: "public func openWrite() {}",
                file: "Names.swift"
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`compound identifier Tests`.Unit {

        @Test
        func `bare top-level Test function is exempt via the attribute clause`() {
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(
                in: "@Test func deadBeefRoundTrip() {}"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `bare top-level qualified Testing Test function is exempt via the attribute clause`() {
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(
                in: "@Testing.Test func deadBeefRoundTrip() {}"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `KNOWN LIMITATION same-file suite leaf name collides with a production type`() {
            let source = """
                @Suite struct Unit {}
                extension Measurement.Unit {
                    static var meterPerSecond: Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`compound identifier Tests` {
        static func findings(inFirstOf files: [String]) -> [Diagnostic.Record] {
            var index = Lint.Source.Index()
            for file in files { index.merge(.collect(from: Parser.parse(source: file))) }
            let parsed = Lint.Source.parsed(from: files[0], file: "test.swift", index: index)
            return Lint.Rule.`compound identifier`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`compound identifier Tests`.Unit {
        @Test
        func `a lone compound property is NOT flagged`() {
            let source = "public struct Shape { public var boundingBox: Int { 0 }; public let accessToken = 0 }"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a property that shares its leading word with a member in another file is flagged`() {
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(inFirstOf: [
                "extension Choice { public var rejectFirst: Int { 0 } }",
                "extension Choice { public var rejectSecond: Int { 0 } }",
            ])
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("leading word `reject` with `rejectSecond`") == true)
        }

        @Test
        func `a property whose leading word is itself a member is flagged`() {
            let source = "public struct Ring { public func push() {}; public var pushCount: Int { 0 } }"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("leading word `push` with `push`") == true)
        }

        @Test
        func `properties that share their trailing word are flagged`() {
            let source = "public struct Cursor { public var readerIndex: Int { 0 }; public var writerIndex: Int { 0 } }"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 2)
            #expect(findings.first?.message.contains("trailing word `index` with `writerIndex`") == true)
        }

        @Test
        func `a property that repeats a word of its type is flagged`() {
            let source = "extension Source.Range { public var textRange: Int { 0 } }"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("repeats `range`, a word of its type `Source.Range`") == true)
        }

        @Test
        func `a member below package visibility does not make a family`() {
            let source = "public struct Cursor { public var readerIndex: Int { 0 }; var writerIndex: Int { 0 } }"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a member of another type does not make a family`() {
            let source = "public struct A { public var readerIndex: Int { 0 } }\npublic struct B { public var writerIndex: Int { 0 } }"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a lone compound function is flagged, and the message names it`() {
            let source = "extension Parser { public func parseWhole(_ bytes: [UInt8]) {} }"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("function `parseWhole` has a compound name") == true)
        }

        @Test
        func `a standard library name in an extension of a Swift type is NOT flagged`() {
            let source = """
                extension Swift::Collection { public func dropFirst(_ count: Cardinal) {} }
                extension Swift.Collection { public func formIndex(after index: inout Ordinal) {} }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a name of the package's own in an extension of a Swift type is flagged`() {
            let source = "extension Swift::FixedWidthInteger { public func rotatedLeft(by count: Int) {} }"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `a standard library name on a type of the package is flagged`() {
            let source = "extension Buffer.Linear { public func dropFirst(_ count: Cardinal) {} }"
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`compound identifier Tests`.`Edge Case` {
        @Test
        func `wrappedValue and projectedValue of a property wrapper are NOT flagged`() {
            let source = """
                @propertyWrapper
                public struct Bound<Value> {
                    public var wrappedValue: Value
                    public var projectedValue: Bound<Value> { self }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `wrappedValue and projectedValue in an extension of a property wrapper are NOT flagged`() {
            let source = """
                @propertyWrapper
                public struct Tracked<Value> {
                    var storage: Value
                }
                extension Tracked {
                    public var wrappedValue: Value { storage }
                    public var projectedValue: Self { self }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `wrappedValue and projectedValue of a type made as a wrapper, with init(wrappedValue:), are NOT flagged`() {
            let source = """
                extension Value {
                    public struct Tracked<Wrapped> {
                        var storage: Wrapped
                        public init(wrappedValue: Wrapped) { storage = wrappedValue }
                    }
                }
                extension Value.Tracked {
                    public var wrappedValue: Wrapped { storage }
                    public var projectedValue: Self { self }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `wrappedValue and projectedValue outside a property wrapper are flagged`() {
            let source = """
                public struct Bound<Value> {
                    public var wrappedValue: Value
                    public var projectedValue: Bound<Value> { self }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 2)
        }

        @Test
        func `other compound names in a property wrapper are flagged`() {
            let source = """
                @propertyWrapper
                public struct Bound<Value> {
                    public var wrappedValue: Value
                    public var readerIndex: Int { 0 }
                    public var writerIndex: Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`compound identifier Tests`.findings(in: source)
            #expect(findings.count == 2)
        }
    }

    extension `Lint.Rule Tests`.`compound identifier Tests`.`Edge Case` {
        @Test
        func `a name that spells a string literal of its own body is not flagged`() {
            let source = """
                extension View { public func preserveAspectRatio(_ value: Fit?) -> Self { attribute("preserveAspectRatio", value) } }
                extension Expression { public func extractVersion() -> Expression { Expression("uuid_extract_version(\\(self))") } }
                extension Selector { public static let nthLastChild = Selector(":nth-last-child(") }
                extension View { public func xlinkHref(_ value: String?) -> Self { attribute("xlink:href", value) } }
                """
            #expect(`Lint.Rule Tests`.`compound identifier Tests`.findings(in: source).isEmpty)
        }

        @Test
        func `a literal with other words or in prose does not exempt the name`() {
            let source = """
                public func openWrite() { log("open write failed") }
                public func walkFiles() { log("walk") }
                """
            #expect(`Lint.Rule Tests`.`compound identifier Tests`.findings(in: source).count == 2)
        }
    }
#endif
