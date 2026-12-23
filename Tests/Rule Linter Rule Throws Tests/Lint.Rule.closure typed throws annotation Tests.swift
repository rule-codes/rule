#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Throws

    enum `Lint.Rule Tests` {}

    extension `Lint.Rule Tests` {
        @Suite
        struct `closure typed throws annotation Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`closure typed throws annotation Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`closure typed throws annotation`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`closure typed throws annotation Tests`.Unit {
        @Test
        func `untyped closure with try inside typed-throws function is flagged`() {
            let source = """
                func f<E: Swift.Error>(_ xs: [Int]) throws(E) -> [Int] {
                    xs.map { try g($0) }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "closure typed throws annotation")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `untyped closure with try inside typed-throws init is flagged`() {
            let source = """
                struct S {
                    init() throws(MyError) {
                        _ = values.map { _ in try work() }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `multiple unannotated closures all flagged`() {
            let source = """
                func f<E: Swift.Error>() throws(E) {
                    let a = xs.map { try g($0) }
                    let b = ys.map { try h($0) }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.count == 2)
        }
    }

    extension `Lint.Rule Tests`.`closure typed throws annotation Tests`.`Edge Case` {
        @Test
        func `closure with explicit throws(E) annotation is NOT flagged`() {
            let source = """
                func f<E: Swift.Error>(_ xs: [Int]) throws(E) -> [Int] {
                    xs.map { (x: Int) throws(E) -> Int in try g(x) }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `closure inside untyped throws function is NOT flagged`() {
            let source = """
                func f(_ xs: [Int]) throws -> [Int] {
                    xs.map { try g($0) }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `closure without try is NOT flagged`() {
            let source = """
                func f<E: Swift.Error>() throws(E) {
                    let xs = [1, 2, 3].map { $0 * 2 }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `closure inside non-throwing function is NOT flagged`() {
            let source = """
                func f() {
                    // would not compile, but visitor should not crash
                    let xs: [Int] = []
                    _ = xs.map { $0 + 1 }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `top-level closure outside any function is NOT flagged`() {
            let source = """
                let xs = [1, 2, 3].map { $0 + 1 }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `nested closure with try and its own throws annotation is NOT flagged`() {
            let source = """
                func f<E: Swift.Error>() throws(E) {
                    _ = xs.map { (x: Int) throws(E) -> Int in
                        ys.map { (y: Int) throws(E) -> Int in try g(y) }.first ?? 0
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `closure within nested non-throws inner function is NOT flagged for that inner`() {
            let source = """
                func f<E: Swift.Error>() throws(E) {
                    func inner() {
                        _ = xs.map { try g($0) }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `expect throws trailing closure with try is NOT flagged`() {
            let source = """
                func f() throws(MyError) {
                    #expect(throws: MyError.self) {
                        try work()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `expect throws with specific error value still exempts the closure`() {
            let source = """
                func f() throws(MyError) {
                    #expect(throws: TestError.expected) {
                        try producer.produce()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `expect without throws: label still flags trailing closure with try`() {
            let source = """
                func f() throws(MyError) {
                    #expect {
                        try predicate()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `closure with only try optional is NOT flagged`() {
            let source = """
                func f<E: Swift.Error>(_ xs: [Int]) throws(E) -> [Int?] {
                    xs.map { try? g($0) }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `closure with only try force is NOT flagged`() {
            let source = """
                func f<E: Swift.Error>(_ xs: [Int]) throws(E) -> [Int] {
                    xs.map { try! g($0) }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `closure with unguarded try nested inside try optional IS flagged`() {
            let source = """
                func f<E: Swift.Error>(_ xs: [Int]) throws(E) -> [Int?] {
                    xs.map { try? g(try h($0)) }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `typed catch with where clause is not exhaustive so the try still fires`() {
            let source = """
                func f<E: Swift.Error>() throws(E) {
                    _ = xs.map { (x: Int) -> Int in
                        do { return try g(x) } catch let e as A where e.isFatal { return .failure(e) }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `catch that forwards via try fallback still propagates`() {
            let source = """
                func f<E: Swift.Error>() throws(E) {
                    _ = xs.map { (x: Int) -> Int in
                        do { return try g(x) } catch { return try fallback() }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `one propagating clause among several defeats materialization`() {
            let source = """
                func f<E: Swift.Error>() throws(E) {
                    _ = xs.map { (x: Int) -> Int in
                        do { return try g(x) } catch is A { return -1 } catch { throw e }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `catch-all that only returns a value materializes the try`() {
            let source = """
                func f<E: Swift.Error>() throws(E) {
                    _ = xs.map { (x: Int) -> Int in
                        do { return try g(x) } catch { return -1 }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `computed property getter with typed throws is a typed-throws context`() {
            let source = """
                var x: Int {
                    get throws(E) {
                        xs.map { try h($0) }.first ?? 0
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `subscript getter with typed throws is a typed-throws context`() {
            let source = """
                subscript(i: Int) -> Int {
                    get throws(E) {
                        xs.map { try h($0) }.first ?? 0
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `explicitly-signed typed throws closure is itself exempt but counts for its children`() {
            let source = """
                let g: (Int) throws(E) -> Void = { (x: Int) throws(E) in
                    xs.map { try h($0) }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `non-expect macro with throws: label does NOT exempt`() {
            let source = """
                func f() throws(MyError) {
                    #customMacro(throws: MyError.self) {
                        try work()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`closure typed throws annotation Tests` {
        @Test
        func `closure passed to an untyped throws parameter is NOT flagged`() {
            let source = """
                func scope<T>(_ body: () throws -> T) rethrows -> T { try body() }
                func read() throws(MyError) {
                    _ = scope { try work() }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `closure passed to an unresolved callee is NOT flagged`() {
            let source = """
                func read() throws(MyError) {
                    try database.read { db in try fetch(db) }
                }
                """
            let findings = `Lint.Rule Tests`.`closure typed throws annotation Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }
#endif
