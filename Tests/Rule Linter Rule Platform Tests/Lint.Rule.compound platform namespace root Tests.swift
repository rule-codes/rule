#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Platform

    extension `Lint.Rule Tests` {
        @Suite
        struct `compound platform namespace root Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`compound platform namespace root Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`compound platform namespace root`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`compound platform namespace root Tests`.Unit {
        @Test
        func `LinuxKernel compound name is flagged`() {
            let source = """
                public enum LinuxKernel {}
                """
            let findings = `Lint.Rule Tests`.`compound platform namespace root Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "compound platform namespace root")
            }
        }

        @Test
        func `KqueueEventNotification compound name is flagged`() {
            let source = """
                public enum KqueueEventNotification {}
                """
            let findings = `Lint.Rule Tests`.`compound platform namespace root Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`compound platform namespace root Tests`.`Edge Case` {
        @Test
        func `Kernel namespace alone is NOT flagged`() {
            let source = """
                public enum Kernel {}
                """
            let findings = `Lint.Rule Tests`.`compound platform namespace root Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension on Kernel is NOT flagged`() {
            let source = """
                extension Kernel.IO {
                    public enum Uring {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound platform namespace root Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `nested type inside enum is NOT flagged`() {
            let source = """
                public enum Outer {
                    public enum LinuxKernel {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound platform namespace root Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `top-level actor with compound platform name is flagged`() {
            let source = """
                actor LinuxKernel {}
                """
            let findings = `Lint.Rule Tests`.`compound platform namespace root Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `compound platform name nested inside an actor is NOT flagged`() {
            let source = """
                actor Reactor {
                    struct LinuxKernelState {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound platform namespace root Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `compound platform name declared inside a function body is NOT flagged`() {
            let source = """
                func f() {
                    enum LinuxKernel {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound platform namespace root Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `AndroidKernel is flagged now that the vocabulary is shared`() {
            let source = """
                enum AndroidKernel {}
                """
            let findings = `Lint.Rule Tests`.`compound platform namespace root Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }
#endif
