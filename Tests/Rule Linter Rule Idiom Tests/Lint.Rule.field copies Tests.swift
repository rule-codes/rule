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
        static func structure(_ names: [String]) -> String {
            let properties = names.map { "let \($0): Int" }.joined(separator: "\n")
            let parameters = names.map { "\($0): Int" }.joined(separator: ", ")
            let stored = names.map { "self.\($0) = \($0)" }.joined(separator: "\n")
            return "struct S {\n\(properties)\ninit(\(parameters)) {\n\(stored)\n}\n}"
        }

        static func findings(in source: String, file: String = "/w/p/Sources/Core/Value.swift") -> [Diagnostic.Record] {
            Lint.Rule.`field copies`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .note).findings
        }

        @Test(arguments: [(4, 0), (5, 1), (9, 1)])
        func `five fields in a row are a finding and four are none`(fields: Int, findings: Int) {
            let names = ["a", "b", "c", "d", "e", "f", "g", "h", "i"].prefix(fields)
            let passed = names.map { "\($0): row.\($0)" }.joined(separator: ", ")
            #expect(Self.findings(in: Self.structure(Swift.Array(names))).count == findings)
            #expect(Self.findings(in: "@Table struct R {}; let value = Value(\(passed))").count == findings)
        }

        @Test
        func `the finding names the first copy, the number of fields and the macro that fits`() throws {
            let initializer = try #require(
                Self.findings(in: Self.structure(["a", "b", "c", "d", "e"])).first
            )
            #expect(initializer.location.line == 8)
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
        func `a converted field ends the row`() {
            #expect(Self.findings(in: "@Table struct R {}; let v = V(a: r.a, b: .init(r.b), c: C(raw: r.c), d: r.d.rawValue, e: r.e)").isEmpty)
        }

        @Test
        func `a row with a column that the value lacks is none, read or made`() {
            let table = "@Table struct R { let id: Int; let a: Int; let b: Int; let c: Int; let d: Int; let e: Int }\n"
            let passed = "a: r.a, b: r.b, c: r.c, d: r.d, e: r.e"
            #expect(Self.findings(in: table + "extension V { init(_ r: R) { self.init(\(passed)) } }").isEmpty)
            #expect(Self.findings(in: table + "extension R { static func of(_ r: V, id: Int) -> R { R(id: id, \(passed)) } }").isEmpty)
            #expect(Self.findings(in: table + "func f(_ r: V) -> R { .init(id: 1, \(passed)) }\nfunc g(_ r: V) -> R { R(\(passed)) }").isEmpty)
        }

        @Test
        func `a row whose every column the value has is a finding, read or made`() {
            let table = "@Table struct R { let a: Int; let b: Int; let c: Int; let d: Int; let e: Int; static let f = 1; var g: Int { a } }\n"
            let passed = "a: r.a, b: r.b, c: r.c, d: r.d, e: r.e"
            #expect(Self.findings(in: table + "extension V { init(_ r: R) { self.init(\(passed)) } }").count == 1)
            #expect(Self.findings(in: table + "extension R { init(_ r: V) { self.init(\(passed)) } }").count == 1)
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
            let source = Self.structure(["a", "b", "c", "d", "e"]).replacing("self.e = e", with: "self.e = e; print(a)")
            #expect(Self.findings(in: source).isEmpty)
        }

        @Test(arguments: [
            "public struct S { public let a: Int; public private(set) var b: Int; let c: Int; let d: Int; let e: Int; init",
            "struct S { let a: Int; let b: Int; let c: Int; let d: Int; let e: Int; var f: [Int] = []; init",
            "struct S { let a: Int; let b: Int; let c: Int; let d: Int; let e: Int; init?",
            "struct S { let b: Int; let a: Int; let c: Int; let d: Int; let e: Int; init",
        ])
        func `an initializer the macro would write otherwise is none`(head: String) {
            let body = "(a: Int, b: Int, c: Int, d: Int, e: Int) { self.a = a; self.b = b; self.c = c; self.d = d; self.e = e } }"
            #expect(Self.findings(in: head + body).isEmpty)
        }

        @Test(arguments: [
            "public struct S { public let a, b: Int; public var c: Int = 0; @Default(1) public let d: Int; public let e: Int?; public init",
            "extension N { public struct S { public let a, b: Int; public var c: Int = 0; @Default(1) public let d: Int; public let e: Int?; public init",
        ])
        func `an initializer the macro writes is a finding, its defaults and all`(head: String) {
            let body = "(a: Int, b: Int, c: Int = 0, d: Int = 1, e: Int?) { self.a = a; self.b = b; self.c = c; self.d = d; self.e = e } }"
            let close = head.hasPrefix("extension") ? " }" : ""
            #expect(Self.findings(in: head + body + close).count == 1)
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
