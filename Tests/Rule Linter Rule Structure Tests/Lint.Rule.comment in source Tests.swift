#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Structure

    enum `Lint.Rule Tests` {}

    extension `Lint.Rule Tests` {
        @Suite
        struct `comment in source Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`comment in source Tests` {
        static func findings(
            _ source: Swift::String,
            file: Swift::String = "Sources/Fixture/Fixture.swift"
        ) -> [Diagnostic.Record] {
            Lint.Rule.`comment in source`
                .observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning)
                .findings
        }
    }

    extension `Lint.Rule Tests`.`comment in source Tests`.Unit {
        @Test
        func `line, block, and documentation comments are each flagged`() {
            let findings = `Lint.Rule Tests`.`comment in source Tests`.findings(
                """
                // Note
                /// A value.
                /* block */
                struct Value {
                    let count = 1 // trailing
                    /** documentation block */
                    let name = ""
                }
                """
            )
            #expect(findings.count == 5)
            #expect(findings[0].message.hasPrefix("[comment in source] [SOURCE-NO-COMMENTS]:"))
        }

        @Test
        func `the disclosure markers the skills require are admitted and WHY is rejected`() {
            let findings = `Lint.Rule Tests`.`comment in source Tests`.findings(
                """
                // SAFETY: Allocated once and never mutated.
                nonisolated(unsafe) let sentinel = 0
                // WHEN TO REMOVE: When structural inference lands.
                // TRACKING: rule-codes/toolchain-issues#1
                extension Container: @unchecked Sendable {}
                struct Storage {
                    // REMOVE-WHEN: The compiler accepts a span here.
                    let pointer: UnsafeRawPointer
                    let count = 1 // SAFETY: never negative
                }
                """
            )
            #expect(findings.isEmpty)
            let why = `Lint.Rule Tests`.`comment in source Tests`.findings("// WHY: Routine narration.\nstruct Value {}")
            #expect(why.count == 1)
        }

        @Test
        func `a marker's continuation lines are admitted`() {
            let findings = `Lint.Rule Tests`.`comment in source Tests`.findings(
                """
                // SAFETY: The pointer is allocated once
                //   and freed only in deinit.
                @safe struct Storage {}
                """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `code without comments is clean`() {
            let findings = `Lint.Rule Tests`.`comment in source Tests`.findings(
                "struct Value {\n    let count = 1\n}"
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`comment in source Tests`.`Edge Case` {
        @Test
        func `swift-linter directives are admitted`() {
            let findings = `Lint.Rule Tests`.`comment in source Tests`.findings(
                """
                // swift-linter:disable:next comment in source
                let value = 1 // swift-linter:disable:this some rule
                """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `swift-format and SwiftLint directives are admitted`() {
            let findings = `Lint.Rule Tests`.`comment in source Tests`.findings(
                """
                // swift-format-ignore: NeverUseForceTry
                let value = try! load()
                // swiftlint:disable:next force_try
                let other = try! load()
                let third = try! load() // swiftlint:disable:this force_try
                """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `comment markers inside string literals are not comments`() {
            let findings = `Lint.Rule Tests`.`comment in source Tests`.findings(
                """
                let a = "// not a comment"
                let b = \"\"\"
                    /// still text
                    \"\"\"
                """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `near misses of the markers are still flagged`() {
            let findings = `Lint.Rule Tests`.`comment in source Tests`.findings(
                """
                // Safety: lower case is not the marker
                // NOTE: not a marker
                // see SAFETY: not at the start
                /* SAFETY: a block comment is not the marker */
                struct Value {}
                """
            )
            #expect(findings.count == 4)
        }

        @Test
        func `a comment after a blank line is not a continuation`() {
            let findings = `Lint.Rule Tests`.`comment in source Tests`.findings(
                """
                // SAFETY: Allocated once.

                // A detached note.
                struct Value {}
                """
            )
            #expect(findings.count == 1)
        }

        @Test
        func `tests are checked too`() {
            let findings = `Lint.Rule Tests`.`comment in source Tests`.findings(
                "// note\nstruct Value {}",
                file: "Tests/Fixture Tests/Fixture Tests.swift"
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`comment in source Tests`.Integration {
        @Test
        func `a license header is flagged line by line`() {
            let findings = `Lint.Rule Tests`.`comment in source Tests`.findings(
                """
                // Copyright (c) 2026 Example
                // Licensed under Apache License v2.0

                struct Value {}
                """,
                file: "/workspace/swift-fixture/Sources/Fixture/Value.swift"
            )
            #expect(findings.count == 2)
        }
    }

    extension `Lint.Rule Tests`.`comment in source Tests`.Integration {
        static func repaired(_ source: Swift::String) -> Swift::String? {
            let proposal = Lint.Rule.`comment in source`.repair(
                Lint.Source.parsed(from: source, file: "Sources/Fixture/Fixture.swift")
            )
            guard case .edits(let edits) = proposal, case .rewrite(_, let contents) = edits.first else {
                return nil
            }
            return contents
        }

        @Test
        func `repair removes whole-line, trailing, and documentation comments and keeps markers`() {
            let repaired = Self.repaired(
                """
                // Header
                import Lint

                /// A value.
                struct Value {
                    /// The count.
                    let count = 1 // trailing
                    /* block */
                    let name = ""
                    // SAFETY: Never mutated.
                    let pointer: UnsafeRawPointer
                }
                """
            )
            #expect(
                repaired == """
                    import Lint

                    struct Value {
                        let count = 1
                        let name = ""
                        // SAFETY: Never mutated.
                        let pointer: UnsafeRawPointer
                    }
                    """
            )
        }

        @Test
        func `repair keeps swift-linter directives`() {
            let source = "// swift-linter:disable:next some rule\nlet value = 1"
            #expect(Lint.Rule.`comment in source`.repair(Lint.Source.parsed(from: source, file: "Sources/Fixture/Fixture.swift")) == .unchanged)
        }

        @Test
        func `repair keeps swift-format and SwiftLint directives`() {
            let repaired = Self.repaired(
                """
                // note
                // swift-format-ignore: NeverUseForceTry
                let value = try! load()
                // swiftlint:disable:next force_try
                let other = try! load()
                """
            )
            #expect(
                repaired == """
                    // swift-format-ignore: NeverUseForceTry
                    let value = try! load()
                    // swiftlint:disable:next force_try
                    let other = try! load()
                    """
            )
        }

        @Test
        func `repaired source is clean`() {
            let repaired = Self.repaired("/// Doc\nfunc f() {} // note\n")
            #expect(repaired.map { `Lint.Rule Tests`.`comment in source Tests`.findings($0).isEmpty } == true)
        }
    }

    extension `Lint.Rule Tests`.`comment in source Tests`.Integration {
        @Test
        func `repair keeps the reason line of a suppression directive`() {
            let repaired = Self.repaired(
                """
                func f() async {
                    // swift-linter:disable:next do throws for typed catch
                    // REASON: Task.sleep throws untyped
                    try? await Task.sleep(for: .seconds(1)) // trailing
                }
                """
            )
            #expect(
                repaired == """
                    func f() async {
                        // swift-linter:disable:next do throws for typed catch
                        // REASON: Task.sleep throws untyped
                        try? await Task.sleep(for: .seconds(1))
                    }
                    """
            )
        }
    }

    extension `Lint.Rule Tests`.`comment in source Tests`.Integration {
        static let counted = "Tests/Allocations/Fixture/Allocations+Fixture Tests.swift"

        @Test
        func `a ceiling line is admitted in a counted call and nowhere else`() {
            let source = """
                extension Allocations {
                    // CEILING: The stream keeps the iterator in one object
                    //   of its own.
                    @Test
                    func `stream`() {}
                }
                """
            #expect(`Lint.Rule Tests`.`comment in source Tests`.findings(source, file: Self.counted).isEmpty)
            #expect(`Lint.Rule Tests`.`comment in source Tests`.findings(source).count == 2)
        }

        @Test
        func `repair writes the documentation of a counted test as its ceiling and removes the rest`() {
            let proposal = Lint.Rule.`comment in source`.repair(
                Lint.Source.parsed(
                    from: """
                        /// The counted calls.
                        extension Allocations {
                            /// A stream keeps the iterator in one object of its own: part of the
                            /// stream the caller asks for.
                            @Test
                            func `stream`() {}

                            /// A value kept.
                            struct Kept {}
                        }
                        """,
                    file: Lint.Source.Name(Self.counted)
                )
            )
            guard case .edits(let edits) = proposal, case .rewrite(_, let repaired) = edits.first else {
                Issue.record("no rewrite")
                return
            }
            #expect(
                repaired == """
                    extension Allocations {
                        // CEILING: A stream keeps the iterator in one object of its own: part of the
                        //   stream the caller asks for.
                        @Test
                        func `stream`() {}

                        struct Kept {}
                    }
                    """
            )
            #expect(`Lint.Rule Tests`.`comment in source Tests`.findings(repaired, file: Self.counted).isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`comment in source Tests`.Integration {
        static let fixture = "Tests/Typechecking/InvalidCoordinateScaling.swift"

        @Test
        func `the verify diagnostics of a test fixture are admitted`() {
            let findings = `Lint.Rule Tests`.`comment in source Tests`.findings(
                """
                import Time

                // expected-error@+1 {{binary operator '*' cannot be applied}}
                let invalid = Time.Coordinate.reference * 2
                let other = invalid + 1 // expected-warning {{never used}}
                // expected-note 2 {{declared here}}
                """,
                file: Self.fixture
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `repair keeps the verify diagnostics of a test fixture and removes the rest`() {
            let proposal = Lint.Rule.`comment in source`.repair(
                Lint.Source.parsed(
                    from: """
                        // A fixture.
                        import Time

                        // expected-error@+1 {{binary operator '*' cannot be applied}}
                        let invalid = Time.Coordinate.reference * 2 // note
                        let other = invalid + 1 // expected-warning {{never used}}
                        """,
                    file: Lint.Source.Name(Self.fixture)
                )
            )
            guard case .edits(let edits) = proposal, case .rewrite(_, let repaired) = edits.first else {
                Issue.record("expected a rewrite")
                return
            }
            #expect(
                repaired == """
                    import Time

                    // expected-error@+1 {{binary operator '*' cannot be applied}}
                    let invalid = Time.Coordinate.reference * 2
                    let other = invalid + 1 // expected-warning {{never used}}
                    """
            )
        }

        @Test
        func `verify diagnostics outside tests are removed`() {
            let repaired = Self.repaired("// expected-error {{a}}\nlet value = 1")
            #expect(repaired == "let value = 1")
        }
    }

    extension `Lint.Rule Tests`.`comment in source Tests`.`Edge Case` {
        @Test
        func `the linter tools version header on the first line gives no finding and is kept by the repair`() {
            let source = "// swift-linter-tools-version: 0.1\nimport Lint\n"
            #expect(`Lint.Rule Tests`.`comment in source Tests`.findings(source).isEmpty)
            #expect(
                Lint.Rule.`comment in source`.repair(Lint.Source.parsed(from: source, file: "Sources/Fixture/Lint.swift"))
                    == .unchanged
            )
        }

        @Test
        func `the linter tools version header below the first line is a finding`() {
            let source = "import Lint\n// swift-linter-tools-version: 0.1\nlet value = 1\n"
            #expect(`Lint.Rule Tests`.`comment in source Tests`.findings(source).count == 1)
        }
    }

    extension `Lint.Rule Tests`.`comment in source Tests`.Unit {
        @Test
        func `a reason under disable next is admitted on a local lock and in Test Support`() {
            let local = """
                func never() {
                    // swift-linter:disable:next lock without reason
                    // REASON: the continuation is resumed once, from any thread.
                    let waiting = Mutex(0)
                }
                """
            #expect(`Lint.Rule Tests`.`comment in source Tests`.findings(local).isEmpty)
            #expect(
                `Lint.Rule Tests`.`comment in source Tests`.findings(local, file: "Sources/Fixture Test Support/Once.swift").isEmpty
            )
        }
    }
#endif
