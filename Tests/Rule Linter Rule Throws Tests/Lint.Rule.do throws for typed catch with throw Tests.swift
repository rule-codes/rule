#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Throws

    extension `Lint.Rule Tests` {
        @Suite
        struct `do throws for typed catch with throw Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`do throws for typed catch with throw Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`do throws for typed catch with throw`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`do throws for typed catch with throw Tests`.Unit {
        @Test
        func `bare do throw catch is flagged`() {
            let source = """
                func f() {
                    do {
                        throw MyError.bar
                    } catch {
                        handle(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch with throw Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "do throws for typed catch with throw")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `throw nested in if is flagged`() {
            let source = """
                func f(_ cond: Bool) {
                    do {
                        if cond {
                            throw MyError.bar
                        }
                    } catch {
                        handle(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch with throw Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `multiple bare do throw blocks all flagged`() {
            let source = """
                func f() {
                    do { throw A.x } catch { handle(error) }
                    do { throw B.y } catch { handle(error) }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch with throw Tests`.findings(in: source)
            #expect(findings.count == 2)
        }
    }

    extension `Lint.Rule Tests`.`do throws for typed catch with throw Tests`.`Edge Case` {
        @Test
        func `typed do throw catch is NOT flagged`() {
            let source = """
                func f() {
                    do throws(MyError) {
                        throw .bar
                    } catch {
                        handle(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch with throw Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `do with try (no throw) is NOT flagged - handled by DoCatchTyped`() {
            let source = """
                func f() {
                    do {
                        try foo()
                    } catch {
                        handle(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch with throw Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `do with both try and throw is NOT flagged here - DoCatchTyped covers it`() {
            let source = """
                func f() {
                    do {
                        try foo()
                        throw MyError.x
                    } catch {
                        handle(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch with throw Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        // swiftlint:disable:next function_name_whitespace
        func
            `do with throw and try only inside a nested closure is flagged - mutual exclusion with DoCatchTyped`()
        {
            let source = """
                func f() {
                    do {
                        register { try handler() }
                        throw MyError.x
                    } catch {
                        handle(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch with throw Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `do throw without catch is NOT flagged`() {
            let source = """
                func f() throws {
                    do {
                        throw MyError.x
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch with throw Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `throw alongside try optional IS flagged - try optional does not propagate`() {
            let source = """
                func f() {
                    do {
                        let x = try? maybeWork()
                        guard let x else { throw MyError.bar }
                        use(x)
                    } catch {
                        handle(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch with throw Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `throw inside nested closure is NOT flagged at outer do`() {
            let source = """
                func f() {
                    do {
                        let _ = { throw MyError.x }
                    } catch {
                        handle(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch with throw Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `throw inside nested do is NOT counted toward outer do`() {
            let source = """
                func f() {
                    do {
                        do throws(MyError) {
                            throw .x
                        } catch {
                            handle(error)
                        }
                    } catch {
                        handle(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch with throw Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }
#endif
