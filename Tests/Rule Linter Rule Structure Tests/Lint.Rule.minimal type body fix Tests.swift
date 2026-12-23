#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Lint_Rule_Testing
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Structure

    extension `Lint.Rule Tests` {
        @Suite
        struct `minimal type body fix Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`minimal type body fix Tests` {
        static func fixed(_ source: String, file: String = "test.swift") -> String? {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`minimal type body`.rewritten(parsed)
        }

        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`minimal type body`.observe(parsed, .warning).findings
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

        static func declines(
            _ source: String,
            sourceLocation: Testing.SourceLocation = #_sourceLocation
        ) {
            #expect(!findings(in: source).isEmpty, sourceLocation: sourceLocation)
            #expect(fixed(source) == nil, sourceLocation: sourceLocation)
        }
    }

    extension `Lint.Rule Tests`.`minimal type body fix Tests`.Unit {
        @Test
        func `a method moves to a same-file extension`() {
            let source = """
                struct Buffer {
                    var x: Int
                    func append(_ value: Int) {}
                }
                """
            `Lint.Rule Tests`.`minimal type body fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source)
            #expect(output?.contains("extension Buffer") == true)
            #expect(output?.contains("func append(_ value: Int) {}") == true)
        }

        @Test
        func `a private stored property stays mutually visible to a moved method`() {
            let source = """
                struct Box {
                    private var storage: Int
                    init(storage: Int) {
                        self.storage = storage
                    }
                    func doubled() -> Int {
                        storage * 2
                    }
                }
                """
            `Lint.Rule Tests`.`minimal type body fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source)
            #expect(output?.contains("private var storage: Int") == true)
            #expect(output?.contains("extension Box") == true)
            #expect(output?.contains("func doubled() -> Int") == true)
        }

        @Test
        func `an enum's computed property and static member move to a same-file extension`() {
            let source = """
                enum State {
                    case idle
                    case running
                    var isIdle: Bool { self == .idle }
                    static let `default` = State.idle
                }
                """
            `Lint.Rule Tests`.`minimal type body fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source)
            #expect(output?.contains("extension State") == true)
            #expect(output?.contains("case idle") == true)
            #expect(output?.contains("var isIdle: Bool") == true)
        }

        @Test
        func `a nested type with only stored properties moves as a whole unit`() {
            let source = """
                struct Outer {
                    var x: Int
                    struct Inner {
                        let y: Int
                    }
                }
                """
            `Lint.Rule Tests`.`minimal type body fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source)
            #expect(output?.contains("extension Outer") == true)
            #expect(output?.contains("struct Inner") == true)
        }

        @Test
        func `every movable member kind in one struct lands in the extension`() {
            let source = """
                struct Kitchen {
                    var x: Int
                    func f() {}
                    var computed: Int { x }
                    static let shared = 0
                    subscript(i: Int) -> Int { i }
                    typealias Alias = Int
                    struct Nested { let z: Int }
                    protocol Requirement { var q: Int { get } }
                }
                """
            `Lint.Rule Tests`.`minimal type body fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source)
            #expect(output?.contains("extension Kitchen") == true)
            #expect(output?.contains("func f() {}") == true)
            #expect(output?.contains("var computed: Int { x }") == true)
            #expect(output?.contains("static let shared = 0") == true)
            #expect(output?.contains("subscript(i: Int) -> Int { i }") == true)
            #expect(output?.contains("typealias Alias = Int") == true)
            #expect(output?.contains("struct Nested") == true)
            #expect(output?.contains("protocol Requirement") == true)
        }

        @Test
        func `a struct in a top-level extension is fixed via a qualified path`() {
            let source = """
                extension Lint.Rule {
                    struct `Foo Tests` {
                        var x: Int
                        func run() {}
                    }
                }
                """
            `Lint.Rule Tests`.`minimal type body fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source)
            #expect(output?.contains("extension Lint.Rule.`Foo Tests`") == true)
            #expect(output?.contains("func run() {}") == true)
        }

        @Test
        func `an already-minimal struct is not rewritten`() {
            let source = """
                struct Buffer {
                    var x: Int
                    init(x: Int) { self.x = x }
                }
                """
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.findings(in: source).isEmpty)
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source) == nil)
        }
    }

    extension `Lint.Rule Tests`.`minimal type body fix Tests`.Unit {
        static func settled(_ source: String) -> String {
            var current = source
            for _ in 0..<8 {
                guard let next = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(current) else { break }
                current = next
            }
            return current
        }

        @Test
        func `a final class's method moves to a same-file extension`() {
            `Lint.Rule Tests`.`minimal type body fix Tests`.roundTrips(
                """
                final class Box {
                    var x: Int = 0
                    func doubled() -> Int { x * 2 }
                }
                """
            )
        }

        @Test
        func `a class no type of the package inherits from is rewritten`() {
            let source = """
                class Box {
                    var x: Int = 0
                    func doubled() -> Int { x * 2 }
                }
                """
            `Lint.Rule Tests`.`minimal type body fix Tests`.roundTrips(source)
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source)?.contains("extension Box") == true)
        }

        @Test
        func `an actor's method moves to a same-file extension`() {
            `Lint.Rule Tests`.`minimal type body fix Tests`.roundTrips(
                """
                actor Box {
                    var x: Int = 0
                    func doubled() -> Int { x * 2 }
                }
                """
            )
        }

        @Test
        func `the extension of an @available struct states the same availability`() {
            let source = """
                @available(macOS 15, *)
                struct Widget {
                    var x: Int
                    func doubled() -> Int { x * 2 }
                }
                """
            `Lint.Rule Tests`.`minimal type body fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source)
            #expect(output?.contains("@available(macOS 15, *)\nextension Widget {") == true)
        }

        @Test
        func `in a file that is one compiler-condition block the extension goes inside the block`() {
            let source = """
                #if !hasFeature(Embedded)
                    struct Foo {
                        var x = 1
                        func doubled() -> Int { x * 2 }
                    }
                #endif
                """
            `Lint.Rule Tests`.`minimal type body fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source)
            #expect(output?.hasSuffix("}\n#endif") == true)
            #expect(output?.contains("extension Foo {") == true)
        }

        @Test
        func `in a file under nested compiler conditions the extension goes inside the innermost block`() {
            let source = """
                #if CloudKit
                    #if canImport(CloudKit)
                        struct Foo {
                            var x = 1
                            func doubled() -> Int { x * 2 }
                        }
                    #endif
                #endif
                """
            `Lint.Rule Tests`.`minimal type body fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source)
            #expect(output?.hasSuffix("}\n    #endif\n#endif") == true)
            #expect(output?.contains("extension Foo {") == true)
        }

        @Test
        func `the extension of a type in an @available extension states that availability`() {
            let source = """
                @available(macOS 15, *)
                extension Parent {
                    struct Inner {
                        var x = 1
                        func doubled() -> Self { .init(x: x * 2) }
                    }
                }
                """
            `Lint.Rule Tests`.`minimal type body fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source)
            #expect(output?.contains("@available(macOS 15, *)\nextension Parent.Inner {") == true)
        }

        @Test
        func `a nested type with members of its own moves whole, and the next round takes its members out`() {
            let source = """
                struct Outer {
                    var y: Int
                    struct Inner {
                        var x: Int
                        func f() {}
                    }
                }
                """
            let first = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source)
            #expect(first?.contains("extension Outer {") == true)
            let settled = Self.settled(source)
            #expect(!Parser.parse(source: settled).hasError)
            #expect(settled.contains("extension Outer.Inner {"))
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.findings(in: settled).isEmpty)
        }

        @Test
        func `a value type nested in a class body is taken out the same way`() {
            let settled = Self.settled(
                """
                final class Outer {
                    struct Inner {
                        var x: Int
                        func f() {}
                    }
                }
                """
            )
            #expect(!Parser.parse(source: settled).hasError)
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.findings(in: settled).isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`minimal type body fix Tests`.`Edge Case` {
        @Test
        func `an open class is not rewritten - a subclass may override its members`() {
            `Lint.Rule Tests`.`minimal type body fix Tests`.declines(
                """
                open class Box {
                    var x: Int = 0
                    func doubled() -> Int { x * 2 }
                }
                """
            )
        }

        @Test
        func `a class with a subclass in the package is not rewritten`() {
            `Lint.Rule Tests`.`minimal type body fix Tests`.declines(
                """
                class Box {
                    var x: Int = 0
                    func doubled() -> Int { x * 2 }
                }

                final class Crate: Box {}
                """
            )
        }

        @Test
        func `a class that specializes a generic superclass keeps that superclass's members in its body`() {
            let source = """
                class Box<Element> {
                    var x: Int = 0
                    func doubled() -> Int { x * 2 }
                }

                final class Crate: Box<Int> {}
                """
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source) == nil)
        }
        @Test
        func `a property with an init accessor stays in the body`() {
            let source = """
                struct Diffing {
                    var raw: Int
                    var diff: Int {
                        @storageRestrictions(initializes: raw)
                        init { raw = newValue }
                        get { raw }
                        set { raw = newValue }
                    }
                    func doubled() -> Int { raw * 2 }
                }
                """
            guard let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source) else {
                Issue.record("expected a partial rewrite")
                return
            }
            #expect(!Parser.parse(source: output).hasError)
            guard let body = output.range(of: "extension Diffing") else {
                Issue.record("expected an extension: \(output)")
                return
            }
            #expect(output[..<body.lowerBound].contains("var diff: Int"))
            #expect(output[body.lowerBound...].contains("func doubled() -> Int"))
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.findings(in: output).isEmpty)
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.fixed(output) == nil)
        }
        @Test
        func `an override stays in the class body`() {
            let source = """
                final class Crate: Box {
                    override func doubled() -> Int { 4 }
                    func tripled() -> Int { 6 }
                }
                """
            guard let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source) else {
                Issue.record("expected a partial rewrite")
                return
            }
            #expect(!Parser.parse(source: output).hasError)
            #expect(output.contains("extension Crate"))
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.findings(in: output).isEmpty)
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.fixed(output) == nil)
        }
        @Test
        func `an open class does not block an unrelated top-level struct's fix`() {
            let source = """
                open class Skipped {
                    var x: Int = 0
                    func doubled() -> Int { x * 2 }
                }

                struct Fixed {
                    var y: Int
                    func tripled() -> Int { y * 3 }
                }
                """
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.findings(in: source).count == 2)
            guard let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source) else {
                Issue.record("expected a partial rewrite")
                return
            }
            #expect(!Parser.parse(source: output).hasError)
            #expect(output.contains("extension Fixed"))
            #expect(output.contains("func tripled() -> Int { y * 3 }"))
            let remaining = `Lint.Rule Tests`.`minimal type body fix Tests`.findings(in: output)
            #expect(remaining.count == 1)
            if remaining.count == 1 {
                #expect(remaining[0].identifier == "minimal type body")
            }
        }
        @Test
        func `an if-guarded member is flagged but declined - unconditional-extension safety`() {
            `Lint.Rule Tests`.`minimal type body fix Tests`.declines(
                """
                struct Foo {
                    var x: Int
                    #if os(Linux)
                    func f() {}
                    #endif
                }
                """
            )
        }

        @Test
        func `an if-guarded member does not block an unrelated movable member in the same type`() {
            let source = """
                struct Foo {
                    var x: Int
                    func plain() {}
                    #if os(Linux)
                    func guarded() {}
                    #endif
                }
                """
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.findings(in: source).count == 2)
            guard let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source) else {
                Issue.record("expected a partial rewrite")
                return
            }
            #expect(!Parser.parse(source: output).hasError)
            #expect(output.contains("extension Foo"))
            #expect(output.contains("func plain() {}"))
            #expect(output.contains("#if os(Linux)"))
            #expect(output.contains("func guarded() {}"))
            let remaining = `Lint.Rule Tests`.`minimal type body fix Tests`.findings(in: output)
            #expect(remaining.count == 1)
        }

        @Test
        func `a resultBuilder-exempt type is not rewritten`() {
            let source = """
                @resultBuilder
                enum MyBuilder {
                    static func buildBlock(_ x: Int) -> Int { x }
                }
                """
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.findings(in: source).isEmpty)
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source) == nil)
        }

        @Test
        func `a Suite-exempt type is not rewritten`() {
            let source = """
                @Suite
                struct `Outer Suite` {
                    @Suite struct Unit {}
                }
                """
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.findings(in: source).isEmpty)
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source) == nil)
        }

        @Test
        func `an attribute list decided by #if is not rewritten`() {
            `Lint.Rule Tests`.`minimal type body fix Tests`.declines(
                """
                #if os(macOS)
                @available(macOS 15, *)
                #endif
                struct Widget {
                    var x: Int
                    func doubled() -> Int { x * 2 }
                }
                """
            )
        }
    }

    extension `Lint.Rule Tests`.`minimal type body fix Tests`.`Edge Case` {
        @Test
        func `a generic parameter suppressed as ~Copyable keeps its suppression in the extension`() {
            let source = """
                struct Box<T: ~Copyable>: ~Copyable {
                    var value: T
                    func peek() -> Int { 0 }
                }
                """
            `Lint.Rule Tests`.`minimal type body fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source)
            #expect(output?.contains("extension Box where T: ~Copyable {") == true)
        }

        @Test
        func `a suppression in the type's where clause is kept too`() {
            let source = """
                struct Pair<A, B>: ~Copyable where A: ~Copyable & ~Escapable {
                    var b: B
                    func f() {}
                }
                """
            let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source)
            #expect(output?.contains("extension Pair where A: ~Copyable & ~Escapable {") == true)
        }
    }

    extension `Lint.Rule Tests`.`minimal type body fix Tests`.`Edge Case` {
        @Test
        func `a type nested in an extension declines when its members name the enclosing type's siblings`() {
            `Lint.Rule Tests`.`minimal type body fix Tests`.declines(
                """
                extension Outer {
                    struct Inner {
                        let x: Int
                        func f() -> Helper { Helper() }
                    }
                }
                """
            )
        }
    }

    extension `Lint.Rule Tests`.`minimal type body fix Tests`.`Edge Case` {
        @Test
        func `a member tracked to a toolchain issue stays in the body and is not reported`() {
            let source = """
                struct Ring<S> {
                    // WHY: debug info built with assertions (Windows) stopped elsewhere.
                    // TRACKING: rule-codes/toolchain-issues#9
                    public typealias Element = S
                    public typealias Index = Int
                    let raw: Int
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body fix Tests`.findings(in: source)
            #expect(findings.count == 1)
            let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source) ?? ""
            #expect(output.contains("// TRACKING: rule-codes/toolchain-issues#9\n    public typealias Element = S\n    let raw"))
            #expect(!output.contains("struct Ring<S> {\n    public typealias Index"))
        }

        @Test
        func `a tracking comment that names no toolchain issue keeps nothing in the body`() {
            let source = """
                struct Ring<S> {
                    // TRACKING: rule-codes/buffer#12
                    public typealias Element = S
                    let raw: Int
                }
                """
            #expect(`Lint.Rule Tests`.`minimal type body fix Tests`.findings(in: source).count == 1)
        }
    }

    extension `Lint.Rule Tests`.`minimal type body fix Tests`.`Edge Case` {
        @Test
        func `members that cannot leave stay in the body when others move`() {
            let source = """
                @propertyWrapper
                struct Box {
                    var wrappedValue: Int
                    static subscript(_enclosingInstance owner: Int) -> Int { owner }
                    func read() -> Int { wrappedValue }
                }
                """
            `Lint.Rule Tests`.`minimal type body fix Tests`.roundTrips(source)
            let output = `Lint.Rule Tests`.`minimal type body fix Tests`.fixed(source)
            #expect(output?.contains("extension Box {\n    func read()") == true)
            #expect(output?.contains("var wrappedValue: Int\n    static subscript") == true)
        }
    }
#endif
