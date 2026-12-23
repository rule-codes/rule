#if Command
    import Compiler
    import Compiler_Symbol_Graph
    import Rule
    import Rule_Usage
    import Testing

    @Suite
    struct `Rule.Usage Tests` {
        static func symbol(_ kind: Swift.String, _ components: [Swift.String]) -> Compiler.Symbol {
            .init(identifier: components.joined(separator: "."), kind: kind, components: components, declaration: "", location: "file:///p/Sources/Kit/Kit.swift")
        }

        @Test
        func `a name's word drops its argument labels and backticks`() {
            #expect(Rule.Usage.Name(module: "Kit", symbol: Self.symbol("method", ["Generator", "unit(as:)"]))?.word == "unit")
            #expect(Rule.Usage.Name(module: "Kit", symbol: Self.symbol("property", ["Logic", "`isTrue`"]))?.word == "isTrue")
            #expect(Rule.Usage.Name(module: "Kit", symbol: Self.symbol("func.op", ["Percent", "+=(_:_:)"]))?.word == "+=")
            #expect(Rule.Usage.Name(module: "Kit", symbol: Self.symbol("struct", ["Pair"]))?.symbol == "Pair")
        }

        @Test
        func `an initializer, a subscript or a builder method is used through its type, an extension block names nothing`() {
            #expect(Rule.Usage.Name(module: "Kit", symbol: Self.symbol("init", ["Pair", "init(_:_:)"]))?.word == "Pair")
            #expect(Rule.Usage.Name(module: "Kit", symbol: Self.symbol("subscript", ["Set", "Reserved", "subscript(_:)"]))?.word == "Reserved")
            #expect(Rule.Usage.Name(module: "Kit", symbol: Self.symbol("type.method", ["Builder", "All", "buildBlock()"]))?.word == "All")
            #expect(Rule.Usage.Name(module: "Kit", symbol: Self.symbol("init", ["init()"])) == nil)
            #expect(Rule.Usage.Name(module: "Kit", symbol: Self.symbol("extension", ["Array"])) == nil)
        }

        @Test
        func `the words of a source leave out comments and string contents`() {
            let words = Rule.Usage.words(
                in: """
                    // swapped is named in a comment only
                    let text = "xnor in a string"
                    let value = pair.first && `default`.lerp(to: 1) + -x
                    """
            )
            #expect(words.isSuperset(of: ["text", "value", "pair", "first", "&&", "default", "lerp", "to", "+", "-", "x", "let"]))
            #expect(!words.contains("swapped"))
            #expect(!words.contains("xnor"))
        }

        @Test
        func `a name is unused when no dependent's words contain it`() {
            let names = [
                Rule.Usage.Name(module: "Kit", symbol: "Logic.xnor(_:_:)", kind: "func", word: "xnor"),
                Rule.Usage.Name(module: "Kit", symbol: "Logic.and(_:_:)", kind: "func", word: "and"),
            ]
            let uses = Rule.Usage.uses(of: names, by: [("a", ["and"]), ("b", ["and", "or"])])
            #expect(uses.map(\.unused) == [true, false])
            #expect(uses[1].dependents == ["a", "b"])
            #expect(Rule.Usage.uses(of: names, by: []).allSatisfy { $0.unused })
        }
    }
#endif
