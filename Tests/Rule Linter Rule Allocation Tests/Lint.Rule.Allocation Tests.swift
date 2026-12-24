#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule
    import SwiftParser
    import Testing

    @testable import Rule_Linter_Rule_Allocation

    enum `Lint.Rule Tests` {}

    extension `Lint.Rule Tests` {
        @Suite
        struct `allocation Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`allocation Tests` {
        static let all: [Lint.Rule] = [
            .`transform then reduce`,
            .`sort then extreme`,
            .`array of literal count`,
            .`array of utf8 view`,
            .`transform then join`,
            .`append loop without reserve`,
            .`split then pick`,
            .`actor call in loop`,
        ]

        static func rules(in repository: Lint.Place.Repository) -> [Lint.Rule] {
            all.map { $0.located(in: repository) }
        }

        static func observe(_ rule: Lint.Rule, _ source: Swift::String, path: Swift::String) -> Lint.Rule.Observation {
            rule.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(path)), .note)
        }

        static func observe(_ rule: Lint.Rule, _ control: Lint.Rule.Control) -> Lint.Rule.Observation {
            rule.observe(
                Lint.Source.parsed(
                    from: control.source,
                    file: Lint.Source.Name(control.path.portable),
                    types: Lint.Brand.types(in: Parser.parse(source: control.source)),
                    index: control.index(tree: Parser.parse(source: control.source), parse: { Parser.parse(source: $0) })
                ),
                .note
            )
        }

        static let standard = Lint.Place.Repository("fips-180-4", kind: "standard")
    }

    extension `Lint.Rule Tests`.`allocation Tests`.Unit {
        @Test
        func `every control holds`() {
            for rule in `Lint.Rule Tests`.`allocation Tests`.all {
                for control in rule.controls {
                    let observation = `Lint.Rule Tests`.`allocation Tests`.observe(rule, control)
                    #expect(observation.applicability == control.applicability, "\(control.id.underlying)")
                    #expect(observation.findings.count == control.expectation.count, "\(control.id.underlying)")
                    #expect(observation.findings.allSatisfy { $0.severity == .note }, "\(control.id.underlying)")
                }
            }
        }

        @Test(arguments: [Rule.Kind.atom, .standard, .composition, .extensions])
        func `every library kind is judged`(kind: Rule.Kind) {
            let repository = Lint.Place.Repository("kernel", kind: kind.name)
            for rule in `Lint.Rule Tests`.`allocation Tests`.rules(in: repository) {
                for control in rule.controls where control.expectation.count > 0 {
                    let observation = `Lint.Rule Tests`.`allocation Tests`.observe(rule, control.source, path: control.path.portable)
                    #expect(observation.findings.count == control.expectation.count, "\(control.id.underlying)")
                }
            }
        }

        @Test
        func `the reductions and the utf8 view copy are warnings and every other rule is a note`() {
            let warnings: Swift::Set<Swift::String> = ["transform then reduce", "sort then extreme", "array of utf8 view"]
            for rule in `Lint.Rule Tests`.`allocation Tests`.rules(in: `Lint.Rule Tests`.`allocation Tests`.standard) {
                let expected: Diagnostic.Severity = warnings.contains(rule.id.underlying) ? .warning : .note
                #expect(rule.severity.default == expected, "\(rule.id.underlying)")
            }
        }

        @Test
        func `the measured sites of fips-180-4 and binary are found`() {
            let schedule = "func digest() { var w = [UInt32](repeating: 0, count: 80); w[0] = 1 }"
            let decode = "func decode(_ text: String) { let bytes = Array(text.utf8); let inverse = [UInt8](repeating: 0xFF, count: 256); _ = (bytes, inverse) }"
            let repository = `Lint.Rule Tests`.`allocation Tests`.standard
            let literal = Lint.Rule.`array of literal count`.located(in: repository)
            let utf8 = Lint.Rule.`array of utf8 view`.located(in: repository)
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(literal, schedule, path: "Sources/FIPS 180-4/SHA1.swift").findings.count == 1)
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(literal, decode, path: "Sources/Binary/Base32.swift").findings.isEmpty)
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(utf8, decode, path: "Sources/Binary/Base32.swift").findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`allocation Tests`.`Edge Case` {
        @Test(arguments: [
            ("func f() -> Double { var a = [Double](repeating: 0, count: 24); let b = a; a[0] = b[1]; return a[0] }", 1),
            ("func f() { let a = [UInt32](repeating: 0, count: 8); for x in a { g(x) } }", 1),
            ("func f() { var a = [UInt8](repeating: 0, count: 8); read(into: a.mutableSpan); g(a.count) }", 1),
            ("func f() { let a = [SIMD4<Float>](repeating: .zero, count: 65); g(a[0]) }", 0),
            ("func f() { let a = [SIMD4<Float>](repeating: .zero, count: 64); g(a[0]) }", 1),
            ("func f() { let a = [Int](repeating: 0, count: 129); g(a[0]) }", 0),
            ("func f() { let a = [Int](repeating: 0, count: 0); g(a.count) }", 0),
            ("func f() { let a = [Int](repeating: 0, count: 8); g(a[0..<4]) }", 0),
            ("func f() { var a = [Int](repeating: 0, count: 8); let b = a; a[0] = 1; g(b) }", 0),
            ("func f() { let a = [Int](repeating: 0, count: 8); if g { let a = a; h(a[0]) } }", 1),
            ("func f() { g([Int](repeating: 0, count: 8)) }", 0),
            ("func f() { self.a = [Int](repeating: 0, count: 8) }", 0),
            ("enum E { static let t: Int = { let a = [Int](repeating: 0, count: 8); return a[0] }() }", 0),
        ])
        func `a small array of literal count is judged only where it stays in its function`(source: Swift::String, count: Swift::Int) {
            let rule = Lint.Rule.`array of literal count`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, source, path: "Sources/FIPS 180-4/SHA1.swift").findings.count == count)
        }

        @Test(arguments: [Rule.Kind.control, nil])
        func `tools and repositories without a library kind are not judged`(kind: Rule.Kind?) {
            let repository = Lint.Place.Repository("rule", kind: kind?.name ?? "")
            for rule in `Lint.Rule Tests`.`allocation Tests`.rules(in: repository) {
                let observation = `Lint.Rule Tests`.`allocation Tests`.observe(
                    rule,
                    "func f(_ s: Substring) -> Int { s.split(separator: \" \").count + [1].map { $0 }.count }",
                    path: "Sources/Rule/Words.swift"
                )
                #expect(observation.applicability == .inapplicable, "\(rule.id.underlying)")
                #expect(observation.findings.isEmpty)
            }
        }

        @Test
        func `a macro target file without the import is not judged when a sibling has it`() {
            let rule = Lint.Rule.`transform then reduce`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            let control = Lint.Rule.Control(
                id: "macro sibling",
                source: "func f(_ xs: [Int]) -> Int { xs.map { $0 }.count }",
                path: "Sources/Kernel Macro/Derivation.swift",
                expectation: .clean,
                applicability: .inapplicable,
                files: ["Sources/Kernel Macro/Plugin.swift": "#if Syntax\nimport SwiftCompilerPlugin\n#endif\n"]
            )
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, control).applicability == .inapplicable)
        }

        @Test
        func `an append in a loop of an array declared elsewhere is not judged`() {
            let rule = Lint.Rule.`append loop without reserve`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            let source = "func f(_ out: inout [Int], _ xs: [Int]) { for x in xs { out.append(x) } }"
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, source, path: "Sources/Kernel/A.swift").findings.isEmpty)
        }

        @Test
        func `a plain loop that appends every element to one array is reported`() {
            let rule = Lint.Rule.`append loop without reserve`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            let source = "func f(_ xs: [Int]) -> [Int] { var out: [Int] = []; for x in xs { out.append(x) }; return out }"
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, source, path: "Sources/Kernel/A.swift").findings.count == 1)
        }

        @Test
        func `a loop that appends to two arrays is not reported`() {
            let rule = Lint.Rule.`append loop without reserve`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            let source = """
                func f(_ xs: [Int]) -> ([Int], [Int]) {
                    var even: [Int] = []
                    var odd: [Int] = []
                    for x in xs { if x % 2 == 0 { even.append(x) }; odd.append(x) }
                    return (even, odd)
                }
                """
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, source, path: "Sources/Kernel/A.swift").findings.isEmpty)
        }

        @Test
        func `an append under if or after guard in the loop is not reported`() {
            let rule = Lint.Rule.`append loop without reserve`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            let under = "func f(_ xs: [Int]) -> [Int] { var out: [Int] = []; for x in xs { if x > 0 { out.append(x) } }; return out }"
            let after = "func f(_ xs: [Int]) -> [Int] { var out: [Int] = []; for x in xs { guard x > 0 else { continue }; out.append(x) }; return out }"
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, under, path: "Sources/Kernel/A.swift").findings.isEmpty)
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, after, path: "Sources/Kernel/B.swift").findings.isEmpty)
        }

        @Test
        func `a pack loop is not reported`() {
            let rule = Lint.Rule.`append loop without reserve`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            let source = """
                func f<each T>(_ values: repeat each T) -> [Any] {
                    var out: [Any] = []
                    for value in repeat each values { out.append(value) }
                    return out
                }
                """
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, source, path: "Sources/Kernel/A.swift").findings.isEmpty)
        }
    }
#endif
