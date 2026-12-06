import Rule_Model
import Testing

@testable import Rule_Source

@Test
func `a forEach statement with a named parameter becomes a for loop`() {
    let text = """
        func f(values: [Int]) {
            values.forEach { value in
                print(value)
            }
        }

        """
    #expect(
        Rule.Source.Iteration.rewritten(text) == """
            func f(values: [Int]) {
                for value in values {
                    print(value)
                }
            }

            """
    )
}

@Test
func `the closure argument takes a name the closure does not use, and a return of the closure becomes continue`() {
    let text = """
        func f(values: [Int]) {
            values.filter { $0 > 1 }.forEach {
                guard $0 != 2 else { return }
                print($0, [1].map { $0 + 1 })
            }
        }

        """
    #expect(
        Rule.Source.Iteration.rewritten(text) == """
            func f(values: [Int]) {
                for element in (values.filter { $0 > 1 }) {
                    guard element != 2 else { continue }
                    print(element, [1].map { $0 + 1 })
                }
            }

            """
    )
}

@Test
func `two parameters become a tuple pattern, and a try before a plain sequence goes`() {
    let text = """
        func f(pairs: [Int: Int]) throws {
            try pairs.forEach { (key, value) in try check(key, value) }
        }

        """
    #expect(
        Rule.Source.Iteration.rewritten(text) == """
            func f(pairs: [Int: Int]) throws {
                for (key, value) in pairs { try check(key, value) }
            }

            """
    )
}

@Test
func `nested forEach statements both become loops`() {
    let text = """
        func f(rows: [[Int]]) {
            rows.forEach { row in
                row.forEach { cell in
                    if cell == 0 { return }
                    print(cell)
                }
            }
        }

        """
    #expect(
        Rule.Source.Iteration.rewritten(text) == """
            func f(rows: [[Int]]) {
                for row in rows {
                    for cell in row {
                        if cell == 0 { continue }
                        print(cell)
                    }
                }
            }

            """
    )
}

@Test
func `a forEach the rewrite could change in meaning is left as it is`() {
    let refused = [
        "func f(v: [Int]?) { v?.forEach { print($0) } }\n",
        "func f(v: [Int]) { v.forEach { [weak self] x in print(x) } }\n",
        "func f(v: [Int]) { v.forEach { (x: Int) in print(x) } }\n",
        "func f(v: [Int]) { v.forEach { x in for y in v { if y == x { return } } } }\n",
        "func f(v: [Int]) { v.forEach { x in return print(x) } }\n",
        "func f(v: [[Int]: Int]) { v.forEach { print($0, $1) } }\n",
        "func f(v: [Int]) throws { try load(v).forEach { print($0) } }\n",
        "func f(v: [Int]) { let x: Void = v.forEach { print($0) } }\n",
        "func f(v: [Int]) { v.forEach(print) }\n",
        "func f(v: [Int]) {\n    // swift-format-ignore: ReplaceForEachWithForLoop\n    v.forEach { print($0) }\n}\n",
        "// swift-format-ignore-file\nfunc f(v: [Int]) { v.forEach { print($0) } }\n",
    ]
    for text in refused {
        #expect(Rule.Source.Iteration.rewritten(text) == nil, "\(text)")
    }
    #expect(
        Rule.Source.Iteration.rewritten("func f(v: [Int]) { v.forEach { print(element, $0) } }\n")
            == "func f(v: [Int]) { for item in v { print(element, item) } }\n"
    )
}

@Test
func `a nested function keeps its return, and the loop keeps the statement's comments`() {
    let text = """
        func f(values: [Int]) {
            // Each value.
            values.forEach { value in
                func g() -> Int { return value }
                print(g())
            } // done
        }

        """
    #expect(
        Rule.Source.Iteration.rewritten(text) == """
            func f(values: [Int]) {
                // Each value.
                for value in values {
                    func g() -> Int { return value }
                    print(g())
                } // done
            }

            """
    )
}
