#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Linter
    import SwiftParser
    import SwiftSyntax
    import Testing
    import Text

    @testable import Rule_Linter_Rule_Idiom

    extension `Lint.Rule Tests` {
        @Suite
        struct `counter loop iteration Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`counter loop iteration Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`counter loop iteration`.observe(parsed, .warning).findings
        }

        static func repaired(_ source: String) -> String? {
            let parsed = Lint.Source.parsed(from: source, file: "test.swift")
            let rewriter = IdiomIterationIntentRewriter(arrays: idiomArrayBindings(parsed.tree))
            let rewritten = rewriter.visit(parsed.tree)
            return rewriter.changed ? rewritten.description : nil
        }
    }

    extension `Lint.Rule Tests`.`counter loop iteration Tests`.Unit {
        @Test
        func `a range over a collection's count is flagged`() {
            let source = """
                func op(_ items: [Int]) {
                    for i in 0..<items.count {
                        handle(items[i])
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`counter loop iteration Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(findings.first?.identifier == "counter loop iteration")
            #expect(findings.first?.severity == .warning)
            #expect(findings.first?.message.contains("forEach") == false)
        }

        @Test
        func `the reversed range over a collection's count is flagged`() {
            let source = "func op(_ items: [Int]) { for i in (0..<items.count).reversed() { use(items[i]) } }"
            #expect(`Lint.Rule Tests`.`counter loop iteration Tests`.findings(in: source).count == 1)
        }

        @Test
        func `the repair iterates the collection's indices`() {
            #expect(
                `Lint.Rule Tests`.`counter loop iteration Tests`.repaired(
                    "func op(_ items: [Int]) {\n    for i in 0..<self.items.count {\n        use(items[i])\n    }\n}\n"
                ) == "func op(_ items: [Int]) {\n    for i in self.items.indices {\n        use(items[i])\n    }\n}\n"
            )
            #expect(
                `Lint.Rule Tests`.`counter loop iteration Tests`.repaired(
                    "func op(_ items: [Int]) { for i in (0..<items.count).reversed() { use(items[i]) } }"
                ) == "func op(_ items: [Int]) { for i in items.indices.reversed() { use(items[i]) } }"
            )
        }
    }

    extension `Lint.Rule Tests`.`counter loop iteration Tests`.`Edge Case` {
        @Test
        func `a range that stands for no collection is not flagged and not repaired`() {
            let sources = [
                "func op(_ n: Int) { for index in 1..<n { use(index) } }",
                "func op(_ n: Int) { for i in 0...n { use(i) } }",
                "func op() { for i in 0..<10 { use(i) } }",
                "func op(_ n: Int) { for i in (0..<n).reversed() { use(i) } }",
                "func op(_ first: Int, _ last: Int) { for byte in first...last { use(byte) } }",
                "func op(_ items: [Int]) { for i in 1..<items.count { use(items[i]) } }",
                "func op(_ items: [Int]) { for i in 0...items.count { use(i) } }",
                "func run(_ config: Config) { for _ in 0..<config.iteration.count { measure() } }",
                "func run(_ config: Config) { for run in 0..<config.iteration.count { measure(run) } }",
            ]
            for source in sources {
                #expect(`Lint.Rule Tests`.`counter loop iteration Tests`.findings(in: source).isEmpty, "\(source)")
                #expect(`Lint.Rule Tests`.`counter loop iteration Tests`.repaired(source) == nil, "\(source)")
            }
        }

        @Test
        func `iteration by element, indices, enumeration or stride is not flagged`() {
            let sources = [
                "func op(_ items: [Int]) { for element in items { use(element) } }",
                "func op(_ items: [Int]) { for index in items.indices { use(items[index]) } }",
                "func op(_ items: [Int]) { for (offset, element) in items.enumerated() { use(offset, element) } }",
                "func op(_ total: Int) { for batch in stride(from: 0, to: total, by: 8) { use(batch) } }",
                "func op(_ items: [Int]) { for item in items.reversed() { use(item) } }",
            ]
            for source in sources {
                #expect(`Lint.Rule Tests`.`counter loop iteration Tests`.findings(in: source).isEmpty, "\(source)")
            }
        }
    }

    extension `Lint.Rule Tests`.`counter loop iteration Tests`.`Edge Case` {
        @Test
        func `disable next with a reason is sanctioned`() {
            let tree = Parser.parse(
                source: """
                    // swift-linter:disable:next counter loop iteration
                    // REASON: the index walks two arrays of one count.
                    for index in 0..<items.count { use(items[index], others[index]) }
                    """
            )
            let suppression = Lint.Suppression.scan(tree: tree, converter: SourceLocationConverter(fileName: "test.swift", tree: tree))
            let rule = Lint.Rule.`counter loop iteration`
            #expect(suppression.suppresses(line: Text.Line.Number(3), rule: rule.id, sanctioned: rule.suppression))
        }
    }

    extension `Lint.Rule Tests`.`counter loop iteration Tests`.`Edge Case` {
        @Test
        func `the repair leaves a loop whose counter is used beyond the collection's subscript`() {
            let sources = [
                "func op(_ items: ArraySlice<Int>, _ out: inout [Int]) { for i in 0..<items.count { out[i] = items[i] } }",
                "func op(_ items: [Int]) { for i in 0..<items.count { use(items[i], at: i + 1) } }",
            ]
            for source in sources {
                #expect(`Lint.Rule Tests`.`counter loop iteration Tests`.repaired(source) == nil, "\(source)")
            }
        }
    }

    extension `Lint.Rule Tests`.`counter loop iteration Tests`.`Edge Case` {
        @Test
        func `a loop over a type declared in the file without indices is reported and not repaired`() {
            let source = """
                struct Bytes {
                    var count: Int
                    subscript(index: Int) -> UInt8 { 0 }
                }
                func op(_ original: Bytes) {
                    for i in 0..<original.count {
                        use(original[i])
                    }
                }
                """
            #expect(`Lint.Rule Tests`.`counter loop iteration Tests`.findings(in: source).count == 1)
            #expect(`Lint.Rule Tests`.`counter loop iteration Tests`.repaired(source) == nil)
        }

        @Test
        func `a loop over a value whose type the file does not show is not repaired`() {
            let source = "func op() { for i in 0..<items.count { use(items[i]) } }"
            #expect(`Lint.Rule Tests`.`counter loop iteration Tests`.findings(in: source).count == 1)
            #expect(`Lint.Rule Tests`.`counter loop iteration Tests`.repaired(source) == nil)
        }

        @Test
        func `a loop over an array annotation, literal or span is repaired`() {
            let pairs: [(source: String, repaired: String)] = [
                (
                    "func op() { let items: [Int] = load(); for i in 0..<items.count { use(items[i]) } }",
                    "func op() { let items: [Int] = load(); for i in items.indices { use(items[i]) } }"
                ),
                (
                    "func op() { let items = [1, 2]; for i in 0..<items.count { use(items[i]) } }",
                    "func op() { let items = [1, 2]; for i in items.indices { use(items[i]) } }"
                ),
                (
                    "func op(_ items: inout ContiguousArray<Int>) { for i in 0..<items.count { use(items[i]) } }",
                    "func op(_ items: inout ContiguousArray<Int>) { for i in items.indices { use(items[i]) } }"
                ),
                (
                    "func op(_ items: Span<UInt8>) { for i in 0..<items.count { use(items[i]) } }",
                    "func op(_ items: Span<UInt8>) { for i in items.indices { use(items[i]) } }"
                ),
            ]
            for pair in pairs {
                #expect(`Lint.Rule Tests`.`counter loop iteration Tests`.repaired(pair.source) == pair.repaired, "\(pair.source)")
            }
        }
    }
#endif
