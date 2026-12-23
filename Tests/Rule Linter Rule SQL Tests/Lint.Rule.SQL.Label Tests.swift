#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_SQL

    @Suite
    struct `Lint.Rule.SQL.Label Tests` {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
    }

    extension `Lint.Rule.SQL.Label Tests` {
        static func findings(_ source: Swift::String, file: Swift::String = "Sources/X/Test.swift") -> [Diagnostic.Record] {
            Lint.Rule.`sql label`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
        }
    }

    extension `Lint.Rule.SQL.Label Tests`.Unit {
        @Test
        func `call argument labelled sql fires`() {
            let findings = `Lint.Rule.SQL.Label Tests`.findings(
                """
                func run() throws {
                  try db.execute(sql: "DELETE FROM item")
                  let n = try Int.fetchOne(db, sql: statement)
                }
                """
            )
            #expect(findings.count == 2)
            #expect(findings.first?.identifier == "sql label")
            #expect("\(findings.first?.location.line, default: "")" == "2")
        }

        @Test
        func `parameter declaration labelled sql does not fire`() {
            #expect(`Lint.Rule.SQL.Label Tests`.findings("func execute(sql: String) {}").isEmpty)
        }

        @Test
        func `other labels do not fire`() {
            #expect(`Lint.Rule.SQL.Label Tests`.findings("run(sqlText: x, query: y)").isEmpty)
        }
    }

    extension `Lint.Rule.SQL.Label Tests`.`Edge Case` {
        @Test
        func `subscript and macro arguments fire`() {
            let findings = `Lint.Rule.SQL.Label Tests`.findings(
                """
                let a = cache[sql: key]
                let b = #statement(sql: text)
                """
            )
            #expect(findings.count == 2)
        }

        @Test
        func `tuple element labelled sql does not fire`() {
            #expect(`Lint.Rule.SQL.Label Tests`.findings("let pair = (sql: 1, other: 2)").isEmpty)
        }

        @Test
        func `a test target is exempt`() {
            #expect(`Lint.Rule.SQL.Label Tests`.findings("run(sql: x)", file: "Tests/Almanac Tests/Store.Tests.swift").isEmpty)
        }

        @Test
        func `bare filename still fires`() {
            #expect(`Lint.Rule.SQL.Label Tests`.findings("run(sql: x)", file: "Test.swift").count == 1)
        }

        @Test(arguments: ["Sources/X/Tests/a.swift", "TestsKit/a.swift", "Sources/Tests/a.swift"])
        func `near miss: a Tests segment that is not the first directory still fires`(file: Swift::String) {
            #expect(`Lint.Rule.SQL.Label Tests`.findings("run(sql: x)", file: file).count == 1, "\(file)")
        }

        @Test
        func `message states the rule and the fix`() {
            let message = `Lint.Rule.SQL.Label Tests`.findings("run(sql: x)").first?.message ?? ""
            #expect(message.contains("no `sql:` argument hands raw SQL text"))
            #expect(message.contains("Fix:"))
        }

        @Test
        func `message names no exception list it does not consult`() {
            let message = `Lint.Rule.SQL.Label Tests`.findings("run(sql: x)").first?.message ?? ""
            #expect(!message.contains("Lint.SQL.Exceptions"))
        }
    }
#endif
