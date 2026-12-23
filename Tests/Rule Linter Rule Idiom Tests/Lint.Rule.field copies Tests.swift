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
        struct `field copies Tests` {}
    }

    extension `Lint.Rule Tests`.`field copies Tests` {
        static func findings(in source: String, file: String = "/w/p/Sources/Core/Value.swift") -> [Diagnostic.Record] {
            Lint.Rule.`field copies`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .note).findings
        }

        @Test(arguments: [(4, 0), (5, 1), (9, 1)])
        func `five fields in a row are a finding and four are none`(fields: Int, findings: Int) {
            let names = ["a", "b", "c", "d", "e", "f", "g", "h", "i"].prefix(fields)
            let stored = names.map { "self.\($0) = \($0)" }.joined(separator: "\n")
            let passed = names.map { "\($0): row.\($0)" }.joined(separator: ", ")
            #expect(Self.findings(in: "struct S { init() {\n\(stored)\n} }").count == findings)
            #expect(Self.findings(in: "@Table struct R {}; let value = Value(\(passed))").count == findings)
        }

        @Test
        func `the finding names the first copy, the number of fields and the macro that fits`() throws {
            let initializer = try #require(
                Self.findings(in: "struct S { init() {\nself.a = a\nself.b = b\nself.c = c\nself.d = d\nself.e = e\n} }").first
            )
            #expect(initializer.location.line == 2)
            #expect(initializer.message.contains("5 parameters"))
            #expect(initializer.message.contains("@Memberwise"))
            let conversion = try #require(Self.findings(in: "@Table struct R {}; let v = V(z: 1,\na: r.a, b: r.b, c: r.c, d: r.d, e: r.e)").first)
            #expect(conversion.location.line == 2)
            #expect(conversion.message.contains("from `r`"))
            #expect(conversion.message.contains("@Mapped"))
        }

        @Test
        func `a renamed field ends the row`() {
            #expect(Self.findings(in: "@Table struct R {}; let v = V(a: r.a, b: r.b, c: r.other, d: r.d, e: r.e, f: r.f)").isEmpty)
            #expect(Self.findings(in: "@Table struct R {}; let v = V(z: r.other, a: r.a, b: r.b, c: r.c, d: r.d, e: r.e)").count == 1)
        }

        @Test
        func `a converted field is still a copy`() {
            #expect(Self.findings(in: "@Table struct R {}; let v = V(a: r.a, b: .init(r.b), c: C(raw: r.c), d: r.d.rawValue, e: r.e)").count == 1)
        }

        @Test
        func `copies from two values are two rows`() {
            #expect(Self.findings(in: "@Table struct R {}; let v = V(a: r.a, b: r.b, c: r.c, d: s.d, e: s.e, f: s.f)").isEmpty)
        }

        @Test
        func `parameters passed on, and an initializer of a class, are none`() {
            #expect(Self.findings(in: "@Table struct R {}; let v = V(a: a, b: b, c: c, d: d, e: e)").isEmpty)
            #expect(Self.findings(in: "final class S { init() { self.a = a; self.b = b; self.c = c; self.d = d; self.e = e } }").isEmpty)
        }

        @Test
        func `an initializer that also computes a value is none`() {
            let stored = "self.a = a; self.b = b; self.c = c; self.d = d; self.e = e"
            #expect(Self.findings(in: "struct S { init() { \(stored); self.f = f ?? a } }").isEmpty)
        }

        @Test
        func `a copy between two values without a table in the file is none`() {
            #expect(Self.findings(in: "let v = V(a: r.a, b: r.b, c: r.c, d: r.d, e: r.e)").isEmpty)
        }

        @Test
        func `assignments from another value are a finding`() {
            #expect(Self.findings(in: "@Table struct R {}; func f() { x.a = y.a; x.b = y.b; x.c = y.c; x.d = y.d; x.e = y.e }").count == 1)
        }

        @Test(arguments: [
            "@Table struct R {}; let u = q { row, excluded in row.a = excluded.a; row.b = excluded.b; row.c = excluded.c; row.d = excluded.d; row.e = excluded.e }",
            "@Selection struct R {}; let s = q { m in Columns(a: m.a, b: m.b, c: m.c, d: m.d, e: m.e) }",
            "@Selection struct R {}; let s = q { m in R.Columns(a: m.a, b: m.b, c: m.c, d: m.d, e: m.e) }",
        ])
        func `the update of an upsert and a selection of columns are none`(source: String) {
            #expect(Self.findings(in: source).isEmpty)
        }

        @Test
        func `a conversion inside a closure is a finding`() {
            #expect(Self.findings(in: "@Table struct R {}; let v = rows.map { r in V(a: r.a, b: r.b, c: r.c, d: r.d, e: r.e) }").count == 1)
        }

        @Test(arguments: ["Tests/Core Tests/Value Tests.swift", "/w/p/Sources/Core/Generated/Value.swift"])
        func `a test target and generated code are left alone`(file: String) {
            #expect(Self.findings(in: "@Table struct R {}; let v = V(a: r.a, b: r.b, c: r.c, d: r.d, e: r.e)", file: file).isEmpty)
        }
    }
#endif
