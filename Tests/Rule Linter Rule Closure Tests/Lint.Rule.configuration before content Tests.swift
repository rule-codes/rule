#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Closure

    enum `Lint.Rule Tests` {}

    extension `Lint.Rule Tests` {
        @Suite
        struct `configuration before content Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`configuration before content Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`configuration before content`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`configuration before content Tests`.Unit {
        @Test
        func `Options between two domain parameters is flagged`() {
            let source = """
                func perform(on target: Target, options: Options, mode: Mode) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "configuration before content")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `Configuration in the middle is flagged`() {
            let source = """
                func op(a: A, configuration: Configuration, b: B) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Context in the middle with trailing closure is flagged`() {
            let source = """
                func op(a: A, context: Context, b: B, body: () -> Void) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `multiple configuration parameters in the middle each flagged`() {
            let source = """
                func op(a: A, options: Options, b: B, context: Context, c: C) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.count == 2)
        }
    }

    extension `Lint.Rule Tests`.`configuration before content Tests`.`Edge Case` {
        @Test
        func `Options at last non-closure position is NOT flagged`() {
            let source = """
                func perform(on target: Target, mode: Mode, options: Options = []) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Options last before trailing closure is NOT flagged`() {
            let source = """
                func perform(on target: Target, mode: Mode, options: Options = [], body: () -> Void) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Configuration at first position is NOT flagged`() {
            let source = """
                init(_ configuration: Configuration = .default, mode: Mode, target: Target) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `single configuration parameter is NOT flagged`() {
            let source = """
                init(_ configuration: Configuration = .default) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `two parameters with config first is NOT flagged`() {
            let source = """
                init(options: Options = [], extra: Int) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `two parameters with config last is NOT flagged`() {
            let source = """
                init(extra: Int, options: Options = []) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `qualified Foo dot Options counts as configuration type`() {
            let source = """
                func op(a: A, options: Foo.Options, b: B) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `unrelated middle parameter (not config) is NOT flagged`() {
            let source = """
                func op(a: A, mode: Mode, b: B) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `RenderOptions suffix in middle position is flagged`() {
            let source = """
                func op(a: A, settings: RenderOptions, b: B) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `ParseConfiguration suffix in middle position is flagged`() {
            let source = """
                func op(a: A, settings: ParseConfiguration, b: B) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `RequestContext suffix in middle position is flagged`() {
            let source = """
                func op(a: A, settings: RequestContext, b: B) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `suffix mid-name (not ending in a configuration suffix) is NOT flagged`() {
            let source = """
                func op(a: A, settings: OptionsHolder, b: B) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`configuration before content Tests`.`Edge Case` {
        @Test
        func `generic parameter a protocol names as something else is NOT flagged`() {
            let source = """
                func op<Context: Scheduler>(a: A, scheduler: Context, b: B) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `generic parameter of the extended type is read from the same file`() {
            let source = """
                struct Debounce<Upstream, Context> where Context: Scheduler {}
                extension Publishers.Debounce {
                    final class Inner {
                        init(a: A, scheduler: Context, b: B) {}
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `unconstrained generic parameter in the middle is flagged`() {
            let source = """
                func op<Context>(a: A, context: Context, b: B) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `generic parameter constrained to a configuration protocol is flagged`() {
            let source = """
                func op<Context: RequestContext>(a: A, context: Context, b: B) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `member of a generic parameter keeps its own name`() {
            let source = """
                func op<Context: Scheduler>(a: A, options: Context.SchedulerOptions?, b: B) {}
                """
            let findings = `Lint.Rule Tests`.`configuration before content Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }
#endif
