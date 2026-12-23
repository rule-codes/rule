#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Closure

    extension `Lint.Rule Tests` {
        @Suite
        struct `unlabeled lifecycle closure Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`unlabeled lifecycle closure Tests` {
        static func findings(
            in source: String,
            file: String = "Sources/X/Test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`unlabeled lifecycle closure`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`unlabeled lifecycle closure Tests`.Unit {
        @Test
        func `single unlabelled closure is permitted`() {
            let source = """
                func f(_ body: () -> Void) {}
                """
            let findings = `Lint.Rule Tests`.`unlabeled lifecycle closure Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `two closures both unlabelled flags second`() {
            let source = """
                func f(_ body: () -> Void, _ completion: () -> Void) {}
                """
            let findings = `Lint.Rule Tests`.`unlabeled lifecycle closure Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `two closures with second labelled is permitted`() {
            let source = """
                func f(_ body: () -> Void, completion: () -> Void) {}
                """
            let findings = `Lint.Rule Tests`.`unlabeled lifecycle closure Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `three closures with second-and-third unlabelled flags both`() {
            let source = """
                func f(_ body: () -> Void, _ completion: () -> Void, _ teardown: () -> Void) {}
                """
            let findings = `Lint.Rule Tests`.`unlabeled lifecycle closure Tests`.findings(in: source)
            #expect(findings.count == 2)
        }

        @Test
        // swiftlint:disable:next function_name_whitespace
        func
            `non-closure parameter between closures (also a violation but for a different rule) is not flagged here`()
        {
            let source = """
                func f(_ body: () -> Void, count: Int, completion: () -> Void) {}
                """
            let findings = `Lint.Rule Tests`.`unlabeled lifecycle closure Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `init enforces multi-closure labelling`() {
            let source = """
                struct S {
                    init(_ body: () -> Void, _ completion: () -> Void) {}
                }
                """
            let findings = `Lint.Rule Tests`.`unlabeled lifecycle closure Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`unlabeled lifecycle closure Tests`.`Edge Case` {
        @Test
        func `escaping second closure unlabelled is flagged`() {
            let source = """
                func f(_ body: () -> Void, _ completion: @escaping () -> Void) {}
                """
            let findings = `Lint.Rule Tests`.`unlabeled lifecycle closure Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `optional second closure unlabelled is flagged`() {
            let source = """
                func f(_ body: () -> Void, _ completion: (() -> Void)?) {}
                """
            let findings = `Lint.Rule Tests`.`unlabeled lifecycle closure Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `function with non-closure params only is not flagged`() {
            let source = "func f(a: Int, b: String) {}"
            let findings = `Lint.Rule Tests`.`unlabeled lifecycle closure Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`unlabeled lifecycle closure Tests`.Integration {
        static let requirement = """
            public protocol AssertionEffect {
                func callAsFunction(_ condition: @autoclosure () -> Bool, _ message: @autoclosure () -> String)
            }
            """

        static func lines(of members: String) -> [UInt] {
            `Lint.Rule Tests`.`unlabeled lifecycle closure Tests`.findings(in: requirement + "\n" + members)
                .map { $0.location.line.underlying }
        }

        @Test(arguments: [
            "private struct Live: AssertionEffect {",
            "extension Live: AssertionEffect {",
            "extension AssertionEffect {",
            "protocol Test: AssertionEffect {}\nstruct Live: Test {",
        ])
        func `a witness passes and the requirement is reported`(of head: String) {
            let members = """
                \(head)
                    func callAsFunction(_ condition: @autoclosure () -> Bool, _ message: @autoclosure () -> String) {}
                }
                """
            #expect(Self.lines(of: members) == [2])
        }

        @Test
        func `a witness in another extension of a conforming type passes`() {
            let members = """
                struct Live: AssertionEffect {}
                extension Live {
                    func callAsFunction(_ condition: () -> Bool, _ message: () -> String) {}
                }
                """
            #expect(Self.lines(of: members) == [2])
        }

        @Test(arguments: [
            "struct Live { func callAsFunction(_ c: () -> Bool, _ m: () -> String) {} }",
            "struct Live: Other { func callAsFunction(_ c: () -> Bool, _ m: () -> String) {} }",
            "struct Live: AssertionEffect { func other(_ c: () -> Bool, _ m: () -> String) {} }",
            "struct Live: AssertionEffect { func callAsFunction(_ c: () -> Int, _ m: () -> String) {} }",
            "struct Live: AssertionEffect { static func callAsFunction(_ c: () -> Bool, _ m: () -> String) {} }",
            "struct Live: AssertionEffect { func f() { func callAsFunction(_ c: () -> Bool, _ m: () -> String) {} } }",
            "func callAsFunction(_ c: () -> Bool, _ m: () -> String) {}",
        ])
        func `a function that witnesses nothing is reported`(member: String) {
            #expect(Self.lines(of: member) == [2, 4])
        }
    }
#endif
