#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Idiom

    extension `Lint.Rule Tests` {
        @Suite
        struct `standard sequence forEach Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`standard sequence forEach Tests` {
        static func findings(in source: String) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: "test.swift")
            return Lint.Rule.`standard sequence forEach`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`standard sequence forEach Tests`.Unit {
        @Test
        func `a forEach over a range is reported and becomes a for loop`() {
            let text = """
                func f(count: Int) {
                    (0..<count).forEach { index in
                        print(index)
                    }
                }

                """
            #expect(`Lint.Rule Tests`.`standard sequence forEach Tests`.findings(in: text).count == 1)
            #expect(
                Idiom.ForEach.rewritten(text) == """
                    func f(count: Int) {
                        for index in 0..<count {
                            print(index)
                        }
                    }

                    """
            )
        }

        @Test
        func `the closure argument takes a name the closure does not use, and a return of the closure becomes continue`() {
            let text = """
                func f() {
                    [a, b, c].filter { $0 > 1 }.forEach {
                        guard $0 != 2 else { return }
                        print($0, [1].map { $0 + 1 })
                    }
                }

                """
            #expect(
                Idiom.ForEach.rewritten(text) == """
                    func f() {
                        for element in ([a, b, c].filter { $0 > 1 }) {
                            guard element != 2 else { continue }
                            print(element, [1].map { $0 + 1 })
                        }
                    }

                    """
            )
        }

        @Test
        func `two parameters of zip become a tuple pattern`() {
            let text = """
                func f(keys: [Int], values: [Int]) {
                    zip(keys, values).forEach { (key, value) in check(key, value) }
                }

                """
            #expect(
                Idiom.ForEach.rewritten(text) == """
                    func f(keys: [Int], values: [Int]) {
                        for (key, value) in zip(keys, values) { check(key, value) }
                    }

                    """
            )
        }

        @Test
        func `a try before an array literal goes, since only the closure can throw`() {
            let text = """
                func f() throws {
                    try [a, b].forEach { try check($0) }
                }

                """
            #expect(
                Idiom.ForEach.rewritten(text) == """
                    func f() throws {
                        for element in [a, b] { try check(element) }
                    }

                    """
            )
        }

        @Test
        func `enumerated of any receiver is a standard sequence`() {
            let text = "func f(v: [Int]) { v.enumerated().forEach { offset, value in print(offset, value) } }\n"
            #expect(
                Idiom.ForEach.rewritten(text)
                    == "func f(v: [Int]) { for (offset, value) in v.enumerated() { print(offset, value) } }\n"
            )
        }
    }

    extension `Lint.Rule Tests`.`standard sequence forEach Tests`.`Edge Case` {
        @Test
        func `a forEach whose receiver the syntax does not show to be standard is neither reported nor rewritten`() {
            let unknown = [
                "func f(header: Header) { header.bitmap.ones.forEach { bitIndex in use(bitIndex) } }\n",
                "func f(v: [Int]) { v.forEach { print($0) } }\n",
                "func f(v: [Int]) { v.reversed().forEach { print($0) } }\n",
                "func f(buffer: Buffer) { buffer.initialization.forEach { use($0) } }\n",
            ]
            for text in unknown {
                #expect(`Lint.Rule Tests`.`standard sequence forEach Tests`.findings(in: text).isEmpty, "\(text)")
                #expect(Idiom.ForEach.rewritten(text) == nil, "\(text)")
            }
        }

        @Test
        func `a forEach the rewrite could change in meaning is left as it is`() {
            let refused = [
                "func f() { (0..<3).forEach { [weak self] x in print(x) } }\n",
                "func f() { (0..<3).forEach { (x: Int) in print(x) } }\n",
                "func f(v: [Int]) { (0..<3).forEach { x in for y in v { if y == x { return } } } }\n",
                "func f() { (0..<3).forEach { x in return print(x) } }\n",
                "func f() { [1: 2].forEach { print($0, $1) } }\n",
                "func f() { let x: Void = (0..<3).forEach { print($0) } }\n",
                "func f() { (0..<3).forEach(print) }\n",
                "func f() {\n    // swift-format-ignore: ReplaceForEachWithForLoop\n    (0..<3).forEach { print($0) }\n}\n",
                "// swift-format-ignore-file\nfunc f() { (0..<3).forEach { print($0) } }\n",
            ]
            for text in refused {
                #expect(Idiom.ForEach.rewritten(text) == nil, "\(text)")
            }
        }

        @Test
        func `nested forEach statements over standard sequences both become loops, and comments stay`() {
            let text = """
                func f(rows: Int, columns: Int) {
                    // Each cell.
                    (0..<rows).forEach { row in
                        (0..<columns).forEach { column in
                            if column == 0 { return }
                            print(row, column)
                        }
                    } // done
                }

                """
            #expect(
                Idiom.ForEach.rewritten(text) == """
                    func f(rows: Int, columns: Int) {
                        // Each cell.
                        for row in 0..<rows {
                            for column in 0..<columns {
                                if column == 0 { continue }
                                print(row, column)
                            }
                        } // done
                    }

                    """
            )
        }
    }

    extension `Lint.Rule Tests`.`standard sequence forEach Tests`.`Edge Case` {
        @Test
        func `a forEach over literals the closure types is reported and not rewritten`() {
            let range = "func f() { (0..<4).forEach { takesUInt8($0) } }\n"
            let colors = "func f() { [.red, .blue].forEach { paint($0) } }\n"
            let strides = "func f() { stride(from: 0, to: 8, by: 2).enumerated().forEach { use($0) } }\n"
            for text in [range, colors, strides] {
                #expect(`Lint.Rule Tests`.`standard sequence forEach Tests`.findings(in: text).count == 1)
                #expect(Idiom.ForEach.rewritten(text) == nil)
            }
            #expect(Idiom.ForEach.rewritten("func f(n: Int) { (0..<n).forEach { use($0) } }\n") != nil)
        }
    }
#endif
