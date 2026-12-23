#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Structure

    extension `Lint.Rule Tests` {
        @Suite
        struct `minimal type body Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`minimal type body Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`minimal type body`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`minimal type body Tests`.Unit {
        @Test
        func `scene body of an app's main type is not flagged`() {
            let source = """
                import SwiftUI

                @main
                struct App: SwiftUI.App {
                    let book = Book()

                    var body: some Scene {
                        WindowGroup { Panel(store: book) }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source, file: "Hosts/Guestbook/App.swift")
            #expect(findings.isEmpty)
        }

        @Test
        func `other members of an app's main type are flagged`() {
            let source = """
                @main
                struct App: SwiftUI.App {
                    var body: some Scene { WindowGroup { Text(title) } }
                    var title: String { "" }
                    static var shared: some Scene { WindowGroup { Text("") } }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source, file: "Hosts/Guestbook/App.swift")
            #expect(findings.count == 2)
        }

        @Test
        func `method in type body is flagged`() {
            let source = """
                struct Buffer {
                    var x: Int
                    func append(_ value: Int) {}
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "minimal type body")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `override in a class body is not flagged`() {
            let source = """
                class Walker: Base {
                    var depth: Int = 0
                    override func visit(_ node: Node) -> Int { depth }
                    func leave() {}
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `computed property in type body is flagged`() {
            let source = """
                struct State {
                    var raw: Int
                    var isEmpty: Bool { raw == 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `static member is flagged`() {
            let source = """
                struct Foo {
                    var x: Int
                    static let shared = Foo(x: 0)
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `nested struct in type body is flagged`() {
            let source = """
                struct Outer {
                    var x: Int
                    struct Inner {}
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `typealias in type body is flagged`() {
            let source = """
                struct Foo {
                    var x: Int
                    typealias Element = Int
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `subscript in type body is flagged`() {
            let source = """
                struct Foo {
                    var x: Int
                    subscript(index: Int) -> Int { index }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `nested class in type body is flagged`() {
            let source = """
                struct Outer {
                    var x: Int
                    class Inner {}
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `nested enum in type body is flagged`() {
            let source = """
                struct Outer {
                    var x: Int
                    enum Inner { case a }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `nested actor in type body is flagged`() {
            let source = """
                struct Outer {
                    var x: Int
                    actor Inner {}
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `nested protocol in type body is flagged`() {
            let source = """
                struct Outer {
                    var x: Int
                    protocol Inner {}
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `actor with a computed property is flagged - actor body is checked too`() {
            let source = """
                actor Outer {
                    var x: Int = 0
                    var doubled: Int { x * 2 }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `static member with multiple bindings is flagged`() {
            let source = """
                struct Foo {
                    var x: Int
                    static let a = 1, b = 2
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `class var member is flagged`() {
            let source = """
                class Foo {
                    var x: Int = 0
                    class var shared: Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `multiple offending members each flagged`() {
            let source = """
                struct Foo {
                    var x: Int
                    func a() {}
                    var computed: Int { x }
                    static let shared = 0
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 3)
        }
    }

    extension `Lint.Rule Tests`.`minimal type body Tests`.`Edge Case` {
        @Test
        func `stored properties and init only - NOT flagged`() {
            let source = """
                struct Buffer {
                    @usableFromInline
                    var storage: Storage

                    @usableFromInline
                    var count: Int

                    @inlinable
                    public init() {
                        self.storage = Storage()
                        self.count = 0
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `class with deinit - NOT flagged`() {
            let source = """
                class Box {
                    var x: Int
                    init() { self.x = 0 }
                    deinit {}
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `stored property with willSet observer - NOT flagged`() {
            let source = """
                struct S {
                    var x: Int {
                        willSet { print(newValue) }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `stored property with didSet observer - NOT flagged`() {
            let source = """
                struct S {
                    var x: Int {
                        didSet { print(oldValue) }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `enum case is NOT flagged`() {
            let source = """
                enum E {
                    case foo
                    case bar
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `protocol requirements are out of scope - NOT flagged`() {
            let source = """
                protocol P {
                    func op()
                    var name: String { get }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `methods in extension are NOT flagged`() {
            let source = """
                struct Buffer {
                    var x: Int
                }
                extension Buffer {
                    func op() {}
                    var doubled: Int { x * 2 }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `@resultBuilder enum with buildBlock is exempt per RULE-EXEMPT-4`() {
            let source = """
                @resultBuilder
                enum MyBuilder {
                    static func buildBlock(_ x: Int) -> Int { x }
                    static func buildExpression(_ x: Int) -> Int { x }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `nested @resultBuilder struct is exempt per RULE-EXEMPT-4`() {
            let source = """
                struct Outer {
                    var x: Int
                    @resultBuilder
                    struct InnerBuilder {
                        static func buildBlock(_ x: Int) -> Int { x }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `non-resultBuilder struct with static method is still flagged`() {
            let source = """
                struct PlainType {
                    var x: Int
                    static func make() -> PlainType { PlainType(x: 0) }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `@Suite struct holding nested @Suite struct is exempt per RULE-EXEMPT-4`() {
            let source = """
                @Suite
                struct `Outer Suite` {
                    @Suite struct Unit {}
                    @Suite struct `Edge Case` {}
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `nested @Suite struct inside non-@Suite parent is exempt per RULE-EXEMPT-4`() {
            let source = """
                struct Outer {
                    var x: Int
                    @Suite
                    struct `Inner Suite` {}
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `non-@Suite nested type inside non-@Suite parent is still flagged`() {
            let source = """
                struct Outer {
                    var x: Int
                    struct Helper {}
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `@Table struct with a computed column is exempt as macro-generated`() {
            let source = """
                @Table("reminders")
                struct Record {
                    var title: String
                    var isBlank: Bool { title.isEmpty }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `@Reducer struct nesting State and Action is exempt as macro-generated`() {
            let source = """
                @Reducer
                struct Feature {
                    struct State {}
                    enum Action {}
                    var body: some Reducer<State, Action> { EmptyReducer() }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `module-qualified macro attribute is exempt`() {
            let source = """
                @SQLiteData.Selection
                struct Row {
                    let count: Int
                    var isEmpty: Bool { count == 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `nested macro-attributed type inside a plain parent is exempt`() {
            let source = """
                struct Request {
                    var limit: Int
                    @Selection
                    struct Counts { let all: Int }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `@MainActor is not a macro and does not exempt`() {
            let source = """
                @MainActor
                struct Screen {
                    var title: String
                    func present() {}
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `lowercase built-in attributes do not exempt`() {
            let source = """
                @frozen
                struct Value {
                    var x: Int
                    func read() -> Int { x }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `typealias Protocol in type body is exempt per RULE-EXEMPT-5`() {
            let source = """
                enum Carrier {
                    typealias Protocol = _CarrierProtocol
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `typealias backtick-Protocol in type body is exempt per RULE-EXEMPT-5`() {
            let source = """
                enum Carrier {
                    public typealias `Protocol` = Swift.Equatable
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `typealias with other name in type body is still flagged`() {
            let source = """
                enum Carrier {
                    typealias Underlying = SomeOtherType
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `SyntaxVisitor subclass with visit overrides is exempt per RULE-EXEMPT-7`() {
            let source = """
                final class MyVisitor: SyntaxVisitor {
                    var matches: [Int] = []
                    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
                        return .visitChildren
                    }
                    override func visitPost(_ node: StructDeclSyntax) {}
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `SyntaxRewriter subclass with visit overrides is exempt per RULE-EXEMPT-7`() {
            let source = """
                final class MyRewriter: SyntaxRewriter {
                    var count: Int = 0
                    override func visit(_ token: TokenSyntax) -> TokenSyntax {
                        return token
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `SyntaxAnyVisitor subclass is exempt per RULE-EXEMPT-7`() {
            let source = """
                final class AnyVisitor: SyntaxAnyVisitor {
                    var log: [String] = []
                    override func visitAny(_ node: Syntax) -> SyntaxVisitorContinueKind {
                        return .visitChildren
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `qualified SwiftSyntax dot SyntaxVisitor subclass is exempt per RULE-EXEMPT-7`() {
            let source = """
                final class QualifiedVisitor: SwiftSyntax.SyntaxVisitor {
                    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
                        return .skipChildren
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `non-visitor class with a method is still flagged`() {
            let source = """
                final class FakeVisitor: NSObject {
                    var x: Int = 0
                    func visit() {}
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `method guarded by if os is still flagged`() {
            let source = """
                struct Foo {
                    #if os(Linux)
                    func f() {}
                    #endif
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `qualified Testing dot Suite struct is exempt per RULE-EXEMPT-4`() {
            let source = """
                @Testing.Suite struct Foo {
                    @Suite struct Unit {}
                }
                """
            let findings = `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`minimal type body Tests`.`Edge Case` {
        static func count(_ source: Swift::String) -> Swift::Int {
            `Lint.Rule Tests`.`minimal type body Tests`.findings(in: source).count
        }

        @Test
        func `open members of a class are not flagged`() {
            #expect(Self.count("open class Base { open func f() {}\n open var x: Int { 0 }\n open subscript(i: Int) -> Int { i } }") == 0)
        }

        @Test
        func `members a subclass overrides, directly or through another, are not flagged`() {
            let source = """
                class Base<Value> {
                    func receive(subscription: Int) {}
                    var isDone: Bool { true }
                    subscript(index: Int) -> Int { index }
                }
                class Middle<Value>: Base<Value> {}
                extension Wrapper {
                    final class Leaf: Middle<Int> {
                        override func receive(subscription: Int) {}
                        override var isDone: Bool { false }
                        override subscript(position: Int) -> Int { position }
                    }
                }
                """
            #expect(Self.count(source) == 0)
        }

        @Test
        func `a member of a class that is only not final is still flagged`() {
            #expect(Self.count("class Base { func f() {} }\nfinal class Leaf: Base {}") == 1)
        }

        @Test
        func `an override of another label or of an unrelated class does not exempt`() {
            let source = """
                class Base { func f(at index: Int) {} }
                class Leaf: Base { override func f(_ index: Int) {} }
                class Other { }
                class Third: Other { override func f(at index: Int) {} }
                """
            #expect(Self.count(source) == 1)
        }

        @Test
        func `the enclosing-instance subscript of a property wrapper is not flagged`() {
            let source = """
                @propertyWrapper
                struct Published<Value> {
                    var wrappedValue: Value
                    static subscript<Owner>(
                        _enclosingInstance owner: Owner,
                        wrapped wrapped: Int,
                        storage storage: Int
                    ) -> Value { fatalError() }
                }
                """
            #expect(Self.count(source) == 0)
        }

        @Test
        func `another subscript, or the same one outside a property wrapper, is flagged`() {
            #expect(Self.count("@propertyWrapper struct Box { var wrappedValue: Int; static subscript(index: Int) -> Int { index } }") == 1)
            #expect(Self.count("struct Box { static subscript(_enclosingInstance owner: Int) -> Int { owner } }") == 1)
        }

        @Test
        func `a typealias named as an outer generic parameter is not flagged`() {
            let source = """
                extension Publishers { struct MapError<Upstream, Failure> {} }
                extension Publishers.MapError {
                    struct Inner<Downstream> { typealias Failure = Upstream.Failure }
                }
                """
            #expect(Self.count(source) == 0)
        }

        @Test
        func `a typealias with another name or of the type's own parameter is flagged`() {
            #expect(Self.count("struct Map<Failure> {}\nextension Map { struct Inner { typealias Input = Int } }") == 1)
            #expect(Self.count("struct Map<Failure> { typealias Failure = Int }") == 1)
        }
    }
#endif
