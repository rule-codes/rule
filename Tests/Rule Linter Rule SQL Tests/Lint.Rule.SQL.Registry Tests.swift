#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_SQL

    @Suite
    struct `Lint.Rule.SQL.Registry Tests` {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
    }

    extension `Lint.Rule.SQL.Registry Tests` {
        static let library = """
            extension Library {
              func conditions() -> [SQLQueryExpression<Bool>] {
                [#sql(#""actionable""#), #sql(#""flagged""#)]
              }
              static let pending = #sql(#""pending""#)
            }
            """

        static func findings(
            _ source: Swift::String,
            file: Swift::String = "Sources/Almanac SQLite/Library.swift",
            exceptions: Lint.SQL.Exceptions = .none
        ) -> [Diagnostic.Record] {
            Lint.Rule.`sql registry`(exceptions: exceptions)
                .observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
        }
    }

    extension `Lint.Rule.SQL.Registry Tests`.Unit {
        @Test
        func `unlisted sites fire once each`() {
            let findings = `Lint.Rule.SQL.Registry Tests`.findings(`Lint.Rule.SQL.Registry Tests`.library)
            #expect(findings.count == 3)
            #expect(findings[0].message.contains("`Library.conditions()`"))
            #expect(findings[2].message.contains("`Library.pending`"))
        }

        @Test
        func `listed sites with matching counts are clean`() {
            let findings = `Lint.Rule.SQL.Registry Tests`.findings(
                `Lint.Rule.SQL.Registry Tests`.library,
                exceptions: [
                    .init(
                        file: "Sources/Almanac SQLite/Library.swift",
                        declaration: "Library.conditions()",
                        sites: 2,
                        reason: "mailbox predicates over a JSON column"
                    ),
                    .init(
                        file: "Sources/Almanac SQLite/Library.swift",
                        declaration: "Library.pending",
                        reason: "boolean column used as a predicate"
                    ),
                ]
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `site count mismatch fires`() {
            let findings = `Lint.Rule.SQL.Registry Tests`.findings(
                `Lint.Rule.SQL.Registry Tests`.library,
                exceptions: [
                    .init(file: "Sources/Almanac SQLite/Library.swift", declaration: "Library.conditions()", reason: "r"),
                    .init(file: "Sources/Almanac SQLite/Library.swift", declaration: "Library.pending", reason: "r"),
                ]
            )
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("listed with 1") == true)
        }

        @Test
        func `stale declaration entry fires`() {
            let findings = `Lint.Rule.SQL.Registry Tests`.findings(
                "struct Library {}",
                exceptions: [
                    .init(file: "Sources/Almanac SQLite/Library.swift", declaration: "Library.gone()", reason: "r")
                ]
            )
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("stale entry") == true)
        }

        @Test
        func `message names the list and the fix`() {
            let message = `Lint.Rule.SQL.Registry Tests`.findings("let x = #sql(\"1\")").first?.message ?? ""
            #expect(message.contains("is listed in `Lint.SQL.Exceptions`"))
            #expect(message.contains("Fix:"))
        }
    }

    extension `Lint.Rule.SQL.Registry Tests`.Unit {
        @Test
        func `schema target is exempt and inapplicable`() {
            let observation = Lint.Rule.`sql registry`(exceptions: .none).observe(
                Lint.Source.parsed(from: "let v = #sql(\"CREATE TABLE t (id)\")", file: "Sources/Almanac Schema/V1.swift"),
                .warning
            )
            #expect(observation.findings.isEmpty)
            #expect(observation.applicability == .inapplicable)
        }

        @Test
        func `a test target is exempt and inapplicable`() {
            let observation = Lint.Rule.`sql registry`(exceptions: .none).observe(
                Lint.Source.parsed(from: "let v = #sql(\"SELECT 1\")", file: "Tests/Almanac Tests/Schema.Tests.swift"),
                .warning
            )
            #expect(observation.findings.isEmpty)
            #expect(observation.applicability == .inapplicable)
        }

        @Test
        func `schema target in a nested directory is exempt`() {
            let findings = `Lint.Rule.SQL.Registry Tests`.findings(
                "let v = #sql(\"1\")",
                file: "Sources/Almanac Schema/Versions/V1.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test(arguments: [
            "Test.swift",
            "Almanac Schema.swift",
            "Sources/Almanac Schema.swift",
            "Sources/Schema/V1.swift",
            "Sources/AlmanacSchema/V1.swift",
            "Sources/Almanac Schema Tests/V1.swift",
            "Sources/Almanac/Almanac Schema/V1.swift",
            "Schema/ Schema/V1.swift",
            "Sources/ Schema/V1.swift",
        ])
        func `near misses still fire`(file: Swift::String) {
            #expect(`Lint.Rule.SQL.Registry Tests`.findings("let v = #sql(\"1\")", file: file).count == 1)
        }
    }

    extension `Lint.Rule.SQL.Registry Tests`.`Edge Case` {
        @Test
        func `top-level and nested declaration identities`() {
            let findings = `Lint.Rule.SQL.Registry Tests`.findings(
                """
                let a = #sql("1")
                enum Outer {
                  struct Inner {
                    init(x: Int, _ y: Int) { _ = #sql("2") }
                    subscript(index: Int) -> Int { _ = #sql("3"); return 0 }
                  }
                }
                """
            )
            let messages = findings.map(\.message)
            #expect(messages.count == 3)
            #expect(messages[0].contains("`(top level)`") || messages[0].contains("`a`"))
            #expect(messages[1].contains("`Outer.Inner.init(x:_:)`"))
            #expect(messages[2].contains("`Outer.Inner.subscript(index:)`"))
        }

        @Test
        func `entry for another file does not cover the site`() {
            let findings = `Lint.Rule.SQL.Registry Tests`.findings(
                "let a = #sql(\"1\")",
                exceptions: [.init(file: "Sources/Other/Library.swift", declaration: "a", reason: "r")]
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule.SQL.Registry Tests`.Unit {
        static let manifest = "// swift-tools-version: 6.4\nimport PackageDescription\n"

        static func registryFindings(_ exceptions: Lint.SQL.Exceptions) throws -> [Diagnostic.Record] {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": manifest,
                "Sources/Almanac SQLite/Library.swift": "let a = #sql(\"1\")",
            ])
            return Lint.Rule.`sql registry`(exceptions: exceptions)
                .observe(fixture.parsed("Package.swift"), .warning).findings
        }

        @Test
        func `sound entry is clean at the package root`() throws {
            let findings = try Self.registryFindings([
                .init(file: "Sources/Almanac SQLite/Library.swift", declaration: "a", reason: "fragment")
            ])
            #expect(findings.isEmpty)
        }

        @Test
        func `missing file is a stale entry`() throws {
            let findings = try Self.registryFindings([
                .init(file: "Sources/Almanac SQLite/Gone.swift", declaration: "a", reason: "fragment")
            ])
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("does not exist") == true)
        }

        @Test
        func `empty and multi-line reasons fire`() throws {
            let findings = try Self.registryFindings([
                .init(file: "Sources/Almanac SQLite/Library.swift", declaration: "a", reason: "  "),
                .init(file: "Sources/Almanac SQLite/Library.swift", declaration: "b", reason: "one\ntwo"),
            ])
            #expect(findings.count == 2)
        }

        @Test
        func `missing API reason requires a swift-sql issue`() throws {
            let unlinked = try Self.registryFindings([
                .init(file: "Sources/Almanac SQLite/Library.swift", declaration: "a", reason: "swift-sql lacks json_each")
            ])
            #expect(unlinked.count == 1)
            let wrongRepository = try Self.registryFindings([
                .init(file: "Sources/Almanac SQLite/Library.swift", declaration: "a", reason: "missing json_each, rule-codes/sqlite")
            ])
            #expect(wrongRepository.count == 1)
            let noNumber = try Self.registryFindings([
                .init(file: "Sources/Almanac SQLite/Library.swift", declaration: "a", reason: "missing API, rule-codes/sql#")
            ])
            #expect(noNumber.count == 1)
            let linked = try Self.registryFindings([
                .init(file: "Sources/Almanac SQLite/Library.swift", declaration: "a", reason: "Missing json_each (rule-codes/sql#12)")
            ])
            #expect(linked.isEmpty)
            let dismissing = try Self.registryFindings([
                .init(file: "Sources/Almanac SQLite/Library.swift", declaration: "a", reason: "dismissing blacksmith rows")
            ])
            #expect(dismissing.isEmpty)
        }

        @Test
        func `duplicate, zero-site and schema entries fire`() throws {
            let findings = try Self.registryFindings([
                .init(file: "Sources/Almanac SQLite/Library.swift", declaration: "a", reason: "r"),
                .init(file: "Sources/Almanac SQLite/Library.swift", declaration: "a", reason: "r"),
                .init(file: "Sources/Almanac SQLite/Library.swift", declaration: "b", sites: 0, reason: "r"),
                .init(file: "Sources/Almanac Schema/V1.swift", declaration: "v", reason: "r"),
            ])
            let messages = findings.map(\.message)
            #expect(messages.contains { $0.contains("listed more than once") })
            #expect(messages.contains { $0.contains("`sites` is 0") })
            #expect(messages.contains { $0.contains("`… Schema` target, where") })
        }

        @Test
        func `nested Package.swift does not run root checks`() throws {
            let fixture = try Lint.Source.Fixture(files: ["Tools/Package.swift": Self.manifest])
            let findings = Lint.Rule.`sql registry`(exceptions: [
                .init(file: "Sources/Gone.swift", declaration: "a", reason: "")
            ]).observe(fixture.parsed("Tools/Package.swift"), .warning).findings
            #expect(findings.isEmpty)
        }
    }
#endif
