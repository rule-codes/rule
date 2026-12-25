#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Architecture

    extension `Lint.Rule Tests` {
        @Suite
        struct `architecture foundation type Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`architecture foundation type Tests` {
        static func findings(
            in source: String,
            file: String = "Sources/Model Core/Model.swift"
        ) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`architecture foundation type`.observe(parsed, .warning).findings
        }

        @Test
        func `a module-qualified Foundation type is flagged without any import`() {
            let findings = Self.findings(in: "public var payload: Foundation.Data")
            #expect(findings.count == 1)
        }

        @Test
        func `every family member's qualification is flagged`() {
            for module in [
                "Foundation", "FoundationEssentials", "FoundationNetworking", "FoundationXML",
            ] {
                let findings = Self.findings(in: "let value: \(module).Data")
                #expect(findings.count == 1, "expected a finding for \(module).Data")
            }
        }

        @Test
        func `an NS-prefixed class in type position is flagged`() {
            let findings = Self.findings(in: "let lock: NSLock")
            #expect(findings.count == 1)
        }

        @Test
        func `NSObject inheritance is flagged`() {
            let findings = Self.findings(in: "public class Model: NSObject {}")
            #expect(findings.count == 1)
        }

        @Test
        func `an unqualified short Foundation name is deliberately not flagged`() {
            let findings = Self.findings(in: "let payload: Data")
            #expect(findings.isEmpty)
        }

        @Test
        func `an all-caps NS lookalike does not fire`() {
            let findings = Self.findings(in: "let value: NSFW")
            #expect(findings.isEmpty)
        }

        @Test
        func `a nested qualification whose base is not the module does not fire`() {
            let findings = Self.findings(in: "let value: My.Foundation.Custom")
            #expect(findings.isEmpty)
        }

        @Test
        func `a Foundation Integration subtarget is exempt`() {
            let findings = Self.findings(
                in: "public var payload: Foundation.Data",
                file: "Sources/JSON Foundation Integration/Bridge.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a core target merely NAMED with Foundation is not exempted`() {
            let findings = Self.findings(
                in: "let lock: NSLock",
                file: "Sources/HTML Foundation/Render.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `test sources are exempt`() {
            let findings = Self.findings(
                in: "let lock: NSLock",
                file: "Tests/Model Core Tests/Support.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a package manifest is exempt`() {
            let findings = Self.findings(
                in: "let root: Foundation.URL",
                file: "Package.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a qualified use is reported once, not once per component`() {
            let findings = Self.findings(in: "func f() -> Foundation.URL { fatalError() }")
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`architecture foundation type Tests`.`Edge Case` {
        @Test
        func `an NS class is Foundation's even in a file that imports AppKit`() {
            let source = "import AppKit\n\nfinal class Bridge: NSView {\n    var window: NSWindow?\n}"
            #expect(`Lint.Rule Tests`.`architecture foundation type Tests`.findings(in: source, file: "Sources/Model Core/Bridge.swift").count == 2)
        }

        @Test
        func `an NSObject delegate base is Foundation's`() {
            let source = "fileprivate final class Bridge: NSObject, Delegate {}"
            #expect(`Lint.Rule Tests`.`architecture foundation type Tests`.findings(in: source).count == 1)
        }

        @Test
        func `an NS class without an interface framework is still Foundation's`() {
            let source = "import Foundation\n\npublic var count: NSNumber"
            #expect(`Lint.Rule Tests`.`architecture foundation type Tests`.findings(in: source).count == 1)
        }

        @Test
        func `a module-qualified Foundation type is flagged even beside AppKit`() {
            let source = "import AppKit\n\npublic var payload: Foundation.Data"
            #expect(`Lint.Rule Tests`.`architecture foundation type Tests`.findings(in: source, file: "Sources/Model Core/Payload.swift").count == 1)
        }

        @Test
        func `the rule's controls hold`() {
            for outcome in Lint.Rule.`architecture foundation type`.outcomes() { #expect(outcome.holds, "\(outcome)") }
        }
    }

    extension `Lint.Rule Tests`.`architecture foundation type Tests` {
        @Test
        func `a Foundation type in a platform glue target is NOT flagged`() {
            let source = "public var payload: Foundation.Data"
            #expect(Self.findings(in: source, file: "Sources/SQLite CloudKit/Sync.swift").isEmpty)
        }

        @Test
        func `a Foundation type in a target that is not platform glue is flagged`() {
            let source = "public var payload: Foundation.Data"
            #expect(Self.findings(in: source, file: "Sources/SQLite Cloud/Sync.swift").count == 1)
        }

        @Test(arguments: [
            "Sources/Keychain Local Authentication/Requirement.swift",
            "Sources/Apple CloudKit Sync/Sync.Value.swift",
        ])
        func `a target that names a framework after its owner is platform glue`(file: String) {
            #expect(Self.findings(in: "public var count: NSNumber", file: file).isEmpty)
        }

        @Test(arguments: [
            "Sources/Network Cache/Cache.swift",
            "Sources/Keychain Local/Requirement.swift",
        ])
        func `a framework that leads the name or is only half named makes no platform glue`(file: String) {
            #expect(Self.findings(in: "public var count: NSNumber", file: file).count == 1)
        }
    }
#endif
