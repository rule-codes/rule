#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Linter
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite
        struct `fleet word Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`fleet word Tests` {
        static func findings(_ source: Swift::String, standards: Swift::Bool = false) -> Swift::Int {
            let parsed = Lint.Source.parsed(from: source, file: "Sources/SQL/Insert.swift")
            let rule = standards ? Lint.Rule.`fleet word of a standards package` : Lint.Rule.`fleet word`
            return rule.observe(parsed, .warning).findings.count
        }

        static let insert = "  public static func insert(onConflict target: Target) {}\n"
        static let transform = "  public func transform(uppercase text: Text) {}\n"
    }

    extension `Lint.Rule Tests`.`fleet word Tests`.Unit {
        @Test func `insert(onConflict:) is reported without a source`() {
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings("extension SQL.Table {\n" + `Lint.Rule Tests`.`fleet word Tests`.insert + "}") == 1)
        }

        @Test func `insert(onConflict:) is clean with a source on the declaration`() {
            let source = "extension SQL.Table {\n  // SOURCE: PostgreSQL 17, INSERT, ON CONFLICT clause\n" + `Lint.Rule Tests`.`fleet word Tests`.insert + "}"
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source) == 0)
        }

        @Test func `insert(onConflict:) is clean with a source on its extension`() {
            let source = "/// SOURCE: SQLite 3.47, UPSERT\nextension SQL.Table {\n" + `Lint.Rule Tests`.`fleet word Tests`.insert + `Lint.Rule Tests`.`fleet word Tests`.insert + "}"
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source) == 0)
        }

        @Test func `a CSS keyword outside an enum case is reported without a source in every package`() {
            let source = "extension W3C.CSS {\n" + `Lint.Rule Tests`.`fleet word Tests`.transform + "}"
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source) == 1)
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source, standards: true) == 1)
        }

        @Test func `a CSS keyword outside an enum case is clean with a source in every package`() {
            let source = "extension W3C.CSS {\n  // SOURCE: CSS Text Module Level 3, 2.1 text-transform\n" + `Lint.Rule Tests`.`fleet word Tests`.transform + "}"
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source) == 0)
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source, standards: true) == 0)
        }

        @Test func `a CSS keyword as an enum case is clean with a source outside standards packages`() {
            let source = "// SOURCE: CSS Text Module Level 3, 2.1 text-transform\npublic enum TextTransform { case uppercase }"
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source) == 0)
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings("public enum TextTransform { case uppercase }") == 1)
        }

        @Test func `the rule's controls hold`() {
            for rule in [Lint.Rule.`fleet word`, Lint.Rule.`fleet word of a standards package`] {
                for outcome in rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }

    extension `Lint.Rule Tests`.`fleet word Tests`.`Edge Case` {
        @Test func `an empty source is reported and admits no word`() {
            let source = "extension SQL.Table {\n  // SOURCE:\n" + `Lint.Rule Tests`.`fleet word Tests`.insert + "}"
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source) == 2)
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source, standards: true) == 2)
        }

        @Test func `an empty source on a declaration without a fleet word is reported`() {
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings("// SOURCE:   \npublic struct Row {}") == 1)
        }

        @Test func `a source on one declaration admits no word of the next`() {
            let source = "extension SQL.Table {\n  // SOURCE: PostgreSQL 17, INSERT\n" + `Lint.Rule Tests`.`fleet word Tests`.insert + `Lint.Rule Tests`.`fleet word Tests`.insert + "}"
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source) == 1)
        }
    }
#endif
