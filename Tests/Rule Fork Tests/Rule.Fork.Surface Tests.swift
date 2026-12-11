import Compiler
import Compiler_Symbol_Graph
import Rule
import Testing

@testable import Rule_Fork

@Suite struct `Rule.Fork.Surface Tests` {
    typealias Surface = Rule.Fork.Surface
    typealias Symbol = Compiler.Symbol

    static let box = Symbol(identifier: "s:3BoxAAV", kind: "struct", components: ["Box"], declaration: "struct Box", signature: "structBox")

    static func value(_ declaration: Swift.String, identifier: Swift.String = "s:3BoxAAV5valueSivp", access: Swift.String = "public") -> Symbol {
        Symbol(
            identifier: identifier,
            kind: "property",
            components: ["Box", "value"],
            access: access,
            declaration: declaration,
            signature: Swift.String(declaration.filter { !$0.isWhitespace })
        )
    }

    static func graph(_ symbols: [Symbol], _ relationships: [Symbol.Relationship] = [], module: Swift.String = "Box") -> Symbol.Graph {
        Symbol.Graph(module: module, symbols: symbols, relationships: relationships)
    }

    static let sendable = Symbol.Relationship(kind: "conformsTo", source: "s:3BoxAAV", target: "s:s8SendableP", fallback: "Swift.Sendable")

    @Test func `equal graphs have no gap, whatever file a symbol is in and however a fallback is spelled`() {
        let upstream = [Self.graph([Self.box, Self.value("var value: Int { get set }")], [Self.sendable])]
        let plain = Symbol.Relationship(kind: "conformsTo", source: "s:3BoxAAV", target: "s:s8SendableP")
        let fork = [Self.graph([Self.value("var value: Int { get set }")]), Self.graph([Self.box], [plain])]
        #expect(Surface.gaps(upstream: upstream, fork: fork).isEmpty)
    }

    @Test func `a symbol the fork lacks is missing, and one only the fork has is added`() {
        let extra = Symbol(identifier: "s:3Box5ExtraV", kind: "struct", components: ["Extra"], declaration: "struct Extra")
        let gaps = Surface.gaps(
            upstream: [Self.graph([Self.box, Self.value("var value: Int")])],
            fork: [Self.graph([Self.box, extra])]
        )
        #expect(
            gaps == [
                .init(kind: .missing, module: "Box", symbol: "Box.value", upstream: "var value: Int", message: "the fork declares no property Box.value"),
                .init(kind: .added, module: "Box", symbol: "Extra", fork: "struct Extra", message: "the upstream declares no struct Extra"),
            ]
        )
    }

    @Test func `a symbol with the same identifier and another declaration or access is different`() {
        let gaps = Surface.gaps(
            upstream: [Self.graph([Self.value("var value: Int { get set }", access: "open")])],
            fork: [Self.graph([Self.value("var value: Int { get }")])]
        )
        #expect(
            gaps == [
                .init(
                    kind: .different,
                    module: "Box",
                    symbol: "Box.value",
                    upstream: "var value: Int { get set }",
                    fork: "var value: Int { get }",
                    message: "the access is public, upstream open; the declaration differs"
                )
            ]
        )
    }

    @Test func `a symbol of the same name with another identifier is different, not missing and added`() {
        let gaps = Surface.gaps(
            upstream: [Self.graph([Self.value("var value: Int")])],
            fork: [Self.graph([Self.value("var value: Int", identifier: "s:5Other3BoxV5valueSivp")], module: "Other")]
        )
        #expect(gaps.map(\.kind) == [.different])
        #expect(gaps.first?.message == "the module is Other, upstream Box")
    }

    @Test func `a conformance the fork lacks is a relationship gap, and one it adds is added`() {
        let equatable = Symbol.Relationship(kind: "conformsTo", source: "s:3BoxAAV", target: "s:SQ", fallback: "Swift.Equatable")
        let gaps = Surface.gaps(upstream: [Self.graph([Self.box], [Self.sendable])], fork: [Self.graph([Self.box], [equatable])])
        #expect(gaps.map(\.kind) == [.relationship, .added])
        #expect(gaps.first?.message == "the fork lacks: Box conformsTo Swift.Sendable")
        #expect(gaps.last?.message == "the upstream lacks: Box conformsTo Swift.Equatable")
    }

    @Test func `the version that introduces a symbol is not compared; what deprecates it is`() {
        #expect(Surface.lasting("iOS introduced 16; macOS introduced 13 deprecated 14; * deprecated renamed g()") == "macOS deprecated 14; * deprecated renamed g()")
        let old = Symbol(identifier: "s:3BoxAAV", kind: "struct", components: ["Box"], declaration: "struct Box", availability: "macOS introduced 13")
        let deprecated = Symbol(identifier: "s:3BoxAAV", kind: "struct", components: ["Box"], declaration: "struct Box", availability: "* deprecated")
        let plain = Symbol(identifier: "s:3BoxAAV", kind: "struct", components: ["Box"], declaration: "struct Box")
        #expect(Surface.gaps(upstream: [Self.graph([old])], fork: [Self.graph([plain])]).isEmpty)
        #expect(
            Surface.gaps(upstream: [Self.graph([deprecated])], fork: [Self.graph([plain])]).map(\.message)
                == ["its availability is nothing, upstream * deprecated"]
        )
    }

    static func function(_ declaration: Swift.String, location: Swift.String = "file:///box/Sources/Box/Box.swift") -> Symbol {
        Symbol(
            identifier: "s:3BoxAAV5sleepyyYaF",
            kind: "method",
            components: ["Box", "sleep()"],
            declaration: declaration,
            location: location,
            signature: Swift.String(declaration.filter { !$0.isWhitespace })
        )
    }

    static let mixed = (upstream: Surface.Side(roots: ["/box"]), fork: Surface.Side(nonsending: true, roots: ["/box"]))

    @Test func `a re-exported async function is compared by its explicit mark only`() {
        let theirs = [Self.graph([Self.function("func sleep() async", location: "")])]
        let ours = [Self.graph([Self.function("func sleep() async", location: "file:///box/.build/checkouts/other/Sources/Other.swift")])]
        let marked = [Self.graph([Self.function("@concurrent func sleep() async", location: "")])]
        #expect(Surface.gaps(upstream: theirs, fork: ours, sides: Self.mixed).isEmpty)
        #expect(Surface.gaps(upstream: theirs, fork: marked, sides: Self.mixed).isEmpty)
    }

    @Test func `an async function is compared as what its mark or its package's default makes it`() {
        let plain = [Self.graph([Self.function("func sleep() async")])]
        let concurrent = [Self.graph([Self.function("@concurrent func sleep() async")])]
        let main = [Self.graph([Self.function("@MainActor func sleep() async")])]
        #expect(Surface.gaps(upstream: plain, fork: concurrent, sides: Self.mixed).isEmpty)
        #expect(Surface.gaps(upstream: plain, fork: plain, sides: Self.mixed).map(\.message) == ["the declaration differs"])
        #expect(Surface.gaps(upstream: plain, fork: concurrent, sides: (Self.mixed.fork, Self.mixed.fork)).map(\.message) == ["the declaration differs"])
        #expect(Surface.gaps(upstream: main, fork: main, sides: Self.mixed).isEmpty)
    }

    @Test func `a stored var equals a property to get and set, and not one to get only`() {
        let stored = [Self.graph([Self.value("var value: Int")])]
        #expect(Surface.gaps(upstream: stored, fork: [Self.graph([Self.value("var value: Int { get set }")])]).isEmpty)
        #expect(Surface.gaps(upstream: stored, fork: [Self.graph([Self.value("var value: Int { get }")])]).count == 1)
    }

    @Test func `a type the fork marks frozen is not different: a package has no library evolution`() {
        let frozen = Symbol(identifier: "s:3BoxAAV", kind: "struct", components: ["Box"], declaration: "@frozen struct Box", signature: "@frozenstructBox")
        #expect(Surface.gaps(upstream: [Self.graph([Self.box])], fork: [Self.graph([frozen])]).isEmpty)
    }

    @Test func `an extension's requirement that its type declares itself is no difference`() {
        let generic = Symbol(
            identifier: "s:3BoxAAV",
            kind: "class",
            components: ["Box"],
            declaration: "class Box<Time> where Time : Strideable",
            constraints: ["Time: Strideable"]
        )
        let member = Symbol.Relationship(kind: "memberOf", source: "s:3BoxAAV5valueSivp", target: "s:3BoxAAV")
        func value(_ requirements: [Swift.String]) -> Symbol {
            Symbol(
                identifier: "s:3BoxAAV5valueSivp",
                kind: "property",
                components: ["Box", "value"],
                declaration: "var value: Int",
                requirements: requirements
            )
        }
        let inside = [Self.graph([generic, value([])], [member])]
        let moved = [Self.graph([generic, value(["Time: Strideable"])], [member])]
        let narrowed = [Self.graph([generic, value(["Time: Strideable", "Time: Sendable"])], [member])]
        #expect(Surface.gaps(upstream: inside, fork: moved).isEmpty)
        #expect(Surface.gaps(upstream: moved, fork: inside).isEmpty)
        #expect(Surface.gaps(upstream: inside, fork: narrowed).map(\.message) == ["its extension requires Time: Sendable, upstream nothing"])
    }
}

extension `Rule.Fork.Surface Tests` {
    @Test func `a failed build's cause is its first compiler diagnostic, without terminal colours`() {
        let output = """
            Fetching https://github.com/rule-codes/error from cache
            error: SwiftCompile normal x86_64 /f/Sources/A/Default Reporter.swift failed with a nonzero exit code.
            /f/Sources/A/Default Reporter.swift:1:8: \u{1B}[1;31merror: \u{1B}[1;39mpublic import of 'Foundation' was not used\u{1B}[0;0m \
            [#\u{1B}]8;;https://docs.swift.org/x\u{1B}\\UnusedImportAccess\u{1B}]8;;\u{1B}\\]
            error: Build failed
            """
        #expect(
            Surface.cause(in: output)
                == "/f/Sources/A/Default Reporter.swift:1:8: error: public import of 'Foundation' was not used [#UnusedImportAccess]"
        )
        #expect(Surface.cause(in: "error: fatalError\n") == "error: fatalError")
        #expect(Surface.cause(in: "Build complete!\n").isEmpty)
    }

    @Test func `a fork that cannot be compared still gets a line that says why`() {
        #expect(
            Surface.line(unmeasured: ".", reason: "the compiler wrote no symbol graphs of the fork")
                == "rule codes fork surface: .: not compared: the compiler wrote no symbol graphs of the fork"
        )
    }
}
