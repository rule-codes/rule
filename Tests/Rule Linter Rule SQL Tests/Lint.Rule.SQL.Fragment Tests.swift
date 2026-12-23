#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_SQL

    @Suite
    struct `Lint.Rule.SQL.Fragment Tests` {
        @Suite struct Unit {}
    }

    extension `Lint.Rule.SQL.Fragment Tests` {
        static func findings(
            _ source: Swift::String,
            file: Swift::String = "Sources/Almanac SQLite/Library+SQLite.swift"
        ) -> [Diagnostic.Record] {
            Lint.Rule.`sql fragment`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
        }
    }

    extension `Lint.Rule.SQL.Fragment Tests`.Unit {
        @Test(arguments: [
            #"let a = #sql("SELECT count(*) FROM \(Item.self)", as: Int.self)"#,
            #"let b = #sql("DELETE FROM \(Item.self)")"#,
            #"let c = #sql("PRAGMA quick_check", as: String.self)"#,
            "let d = #sql(\n  \"\"\"\n  WITH \\(Library.letters)\n  SELECT 1\n  \"\"\"\n)",
        ])
        func `whole statements fire`(source: Swift::String) {
            let findings = `Lint.Rule.SQL.Fragment Tests`.findings(source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("whole statement") == true)
        }

        @Test(arguments: [
            ##"let a = #sql(#""listed"."flagged""#, as: Bool.self)"##,
            #"let b = #sql("\"date\" IS NULL, \(Item.columns.id)")"#,
            "let c = #sql(\n  \"\"\"\n  coalesce(\"listed\".\"person\", '') || \\(x)\n  \"\"\"\n)",
        ])
        func `quoted identifiers fire`(source: Swift::String) {
            let findings = `Lint.Rule.SQL.Fragment Tests`.findings(source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("quoted identifier") == true)
        }

        @Test
        func `a fragment without interpolation fires`() {
            let findings = `Lint.Rule.SQL.Fragment Tests`.findings(#"let all = #sql("1", as: Bool.self)"#)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("interpolates nothing") == true)
        }

        @Test(arguments: [
            #"let a = #sql("harvest_matches(\(Listed.columns.text), \(search))", as: Bool.self)"#,
            #"let b = #sql("\(Letter.columns.date) IS NULL", as: Bool.self)"#,
            #"let c = #sql("strftime('%Y', \(Letter.columns.date))", as: String.self)"#,
        ])
        func `interpolated fragments are clean`(source: Swift::String) {
            #expect(`Lint.Rule.SQL.Fragment Tests`.findings(source).isEmpty)
        }
    }

    extension `Lint.Rule.SQL.Fragment Tests`.Unit {
        @Test
        func `schema target is inapplicable`() {
            let observation = Lint.Rule.`sql fragment`.observe(
                Lint.Source.parsed(from: #"let v = #sql("CREATE TABLE t (id)")"#, file: "Sources/Almanac Schema/V1.swift"),
                .warning
            )
            #expect(observation.findings.isEmpty)
            #expect(observation.applicability == .inapplicable)
        }

        @Test
        func `a test target is inapplicable`() {
            let observation = Lint.Rule.`sql fragment`.observe(
                Lint.Source.parsed(from: #"let v = #sql("DELETE FROM \(Item.self)")"#, file: "Tests/Almanac Tests/Store.Tests.swift"),
                .warning
            )
            #expect(observation.findings.isEmpty)
            #expect(observation.applicability == .inapplicable)
        }

        @Test(arguments: [
            "Library.swift",
            "Sources/Almanac/Tests/Library.swift",
            "Sources/Schema/V1.swift",
            "Sources/Almanac Schemas/V1.swift",
            "TestsKit/Library.swift",
        ])
        func `near miss: every other path fires, a bare filename too`(file: Swift::String) {
            let findings = `Lint.Rule.SQL.Fragment Tests`.findings(#"let v = #sql("DELETE FROM \(Item.self)")"#, file: file)
            #expect(findings.count == 1, "\(file)")
        }
    }
#endif
