#if Command
    import Compiler
    import Compiler_Symbol_Graph
    import Rule
    import Testing
    import Version

    @testable import Rule_Fork

    @Suite struct `Rule.Fork.Surface.Offered Tests` {
        typealias Surface = Rule.Fork.Surface
        typealias Symbol = Compiler.Symbol

        static let version = Version.Tools(major: 27, minor: 0)

        static func bindable(_ availability: Swift.String) -> Symbol {
            Symbol(identifier: "s:8Bindable", kind: "struct", components: ["Bindable"], declaration: "struct Bindable", availability: availability)
        }

        static let wrapped = Symbol(identifier: "s:8Bindable5value", kind: "property", components: ["Bindable", "value"], declaration: "var value: Int")
        static let registrar = Symbol(identifier: "s:9Registrar", kind: "struct", components: ["Registrar"], declaration: "struct Registrar")
        static let member = Symbol.Relationship(kind: "memberOf", source: "s:8Bindable5value", target: "s:8Bindable")
        static let sendable = Symbol.Relationship(kind: "conformsTo", source: "s:8Bindable", target: "s:s8SendableP", fallback: "Swift.Sendable")

        static func original(_ availability: Swift.String) -> [Symbol.Graph] {
            [Symbol.Graph(module: "Core", symbols: [bindable(availability), wrapped, registrar], relationships: [member, sendable])]
        }

        static let fork = [Symbol.Graph(module: "Core", symbols: [registrar], relationships: [])]

        @Test func `a type the original obsoletes below the fork's version is no gap, and one line names it and its members`() {
            let offered = Surface.Offered(of: Self.original("iOS obsoleted 17; macOS introduced 10.15 obsoleted 14"), beside: Self.fork, at: Self.version)
            #expect(Surface.gaps(upstream: offered.graphs, fork: Self.fork).isEmpty)
            #expect(
                offered.line
                    == "the original has 2 symbols only below macOS 27.0, the version the fork declares, so a fork without them lacks nothing: "
                    + "Core.Bindable, Core.Bindable.value"
            )
        }

        @Test(arguments: ["", "macOS introduced 10.15", "macOS deprecated 14", "iOS obsoleted 17", "macOS obsoleted 27.1", "macOS introduced 10.15 obsoleted 28"])
        func `a type the original still offers at the fork's version is missing where the fork lacks it`(availability: Swift.String) {
            let offered = Surface.Offered(of: Self.original(availability), beside: Self.fork, at: Self.version)
            #expect(Surface.gaps(upstream: offered.graphs, fork: Self.fork).map(\.symbol) == ["Bindable", "Bindable.value"])
            #expect(Surface.gaps(upstream: offered.graphs, fork: Self.fork).allSatisfy { $0.kind == .missing })
            #expect(offered.line == nil)
        }

        @Test func `a type the original obsoletes and the fork still offers differs in its availability`() {
            let fork = [Symbol.Graph(module: "Core", symbols: [Self.bindable(""), Self.wrapped, Self.registrar], relationships: [Self.member, Self.sendable])]
            let offered = Surface.Offered(of: Self.original("macOS obsoleted 14"), beside: fork, at: Self.version)
            #expect(Surface.gaps(upstream: offered.graphs, fork: fork).map(\.message) == ["its availability is nothing, upstream macOS obsoleted 14"])
        }

        @Test func `an extension block goes with the last member the original obsoletes, and stays with another`() {
            func original(_ others: [Symbol]) -> [Symbol.Graph] {
                let block = Symbol(identifier: "s:e:s:first", kind: "extension", components: ["Array"], declaration: "extension Array")
                let first = Symbol(
                    identifier: "s:first",
                    kind: "method",
                    components: ["Array", "first"],
                    declaration: "func first()",
                    availability: "macOS obsoleted 27.0"
                )
                let members = ([first] + others).map { Symbol.Relationship(kind: "memberOf", source: $0.identifier, target: block.identifier) }
                let extended = Symbol.Relationship(kind: "extensionTo", source: block.identifier, target: "s:Sa")
                return [Symbol.Graph(module: "Core", symbols: [block, first] + others, relationships: members + [extended])]
            }
            let last = Symbol(identifier: "s:last", kind: "method", components: ["Array", "last"], declaration: "func last()")
            #expect(Surface.Offered(of: original([]), beside: [], at: Self.version).graphs.flatMap(\.symbols).isEmpty)
            #expect(Surface.Offered(of: original([last]), beside: [], at: Self.version).graphs.flatMap(\.symbols).map(\.identifier) == ["s:e:s:first", "s:last"])
        }
    }
#endif
