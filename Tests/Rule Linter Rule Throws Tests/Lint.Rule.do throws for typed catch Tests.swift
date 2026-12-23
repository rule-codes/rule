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
        struct `do throws for typed catch Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`do throws for typed catch Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "Sources/X/Test.swift"
        )
            -> [Diagnostic.Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`do throws for typed catch`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`do throws for typed catch Tests`.Unit {
        @Test
        func `bare do try catch is flagged`() {
            let source = """
                func f() {
                    do {
                        try x()
                    } catch {
                        print(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `do throws(E) try catch is permitted`() {
            let source = """
                func f() {
                    do throws(MyError) {
                        try x()
                    } catch {
                        print(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a stated existential do over an untyped callee is permitted`() {
            let source = """
                func f() {
                    do throws(any Swift.Error) {
                        try x()
                    } catch {
                        print(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a stated existential do over a callee the file declares typed is flagged`() {
            let source = """
                func load() throws(MyError) {}
                func f() {
                    do throws(any Error) {
                        try load()
                    } catch {
                        print(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `do without try is not flagged`() {
            let source = """
                func f() {
                    do {
                        let x = 1
                        _ = x
                    } catch {}
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `do without catch is not flagged`() {
            let source = """
                func f() {
                    do {
                        try x()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `try inside a nested closure does NOT count as the do body's own try`() {
            let source = """
                func f() {
                    do {
                        register { try handler() }
                        throw MyError.x
                    } catch {
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`do throws for typed catch Tests`.`Edge Case` {
        @Test
        func `nested do-catch tracked independently`() {
            let source = """
                func f() {
                    do {
                        do throws(MyError) {
                            try x()
                        } catch {
                            print(error)
                        }
                    } catch {
                        print(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `outer do flagged when it contains a direct try plus an inner typed do`() {
            let source = """
                func f() {
                    do {
                        try y()
                        do throws(MyError) {
                            try x()
                        } catch {}
                    } catch { handle(error) }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `do with only try optional is NOT flagged`() {
            let source = """
                func f() {
                    do {
                        let x = try? work()
                        _ = x
                    } catch {
                        print(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `do with only try force is NOT flagged`() {
            let source = """
                func f() {
                    do {
                        let x = try! work()
                        _ = x
                    } catch {
                        print(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `do with unguarded try nested inside try optional IS flagged`() {
            let source = """
                func f() {
                    do {
                        let x = try? outer(try inner())
                        _ = x
                    } catch {
                        print(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `top-level do try catch is flagged`() {
            let source = """
                do {
                    try x()
                } catch { handle(error) }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`do throws for typed catch Tests`.`Edge Case` {
        @Test
        func `catch that never reads error is NOT flagged`() {
            let source = "do { try x() } catch { fallback() }"
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `catch with a cast pattern is NOT flagged`() {
            let source = "do { try x() } catch let failure as MyError { handle(failure) } catch { log(error) }"
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`do throws for typed catch Tests`.`Edge Case` {
        @Test
        func `an untyped callee rethrown as the caller's typed error is NOT flagged`() {
            let source = """
                func serve() async throws(Server.Error) {
                    do {
                        try await application.run()
                    } catch {
                        throw .run(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a rethrow in a function that throws untyped is still flagged`() {
            let source = """
                func serve() async throws {
                    do { try await application.run() } catch { throw Server.Error.run(error) }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `a rethrow of a callee the file declares typed is still flagged`() {
            let source = """
                func load() throws(Read.Error) {}
                func serve() throws(Server.Error) {
                    do { try load() } catch { throw .read(error) }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `a catch that handles the error before rethrowing is still flagged`() {
            let source = """
                func serve() throws(Server.Error) {
                    do { try application.run() } catch {
                        log(error)
                        throw .run(error)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`do throws for typed catch Tests`.`Edge Case` {
        @Test
        func `a wrapper named like the untyped API it wraps is NOT flagged`() {
            let source = """
                func run() async throws(Server.Error) {
                    do { try await application.run() } catch { throw .run(error) }
                }
                """
            let findings = `Lint.Rule Tests`.`do throws for typed catch Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }
#endif
