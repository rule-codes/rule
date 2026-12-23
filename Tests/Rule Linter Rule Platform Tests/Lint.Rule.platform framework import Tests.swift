#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing
    import Text

    @testable import Rule_Linter_Rule_Platform

    extension `Lint.Rule Tests` {
        @Suite
        struct `platform framework import Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`platform framework import Tests` {
        static func findings(_ source: Swift::String, file: Swift::String) -> [Diagnostic.Record] {
            Lint.Rule.`platform framework import`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`platform framework import Tests`.Unit {
        @Test
        func `the primary target importing SwiftUI is flagged at the import`() {
            let findings = `Lint.Rule Tests`.`platform framework import Tests`.findings(
                "import Foundation\nimport SwiftUI\n",
                file: "Sources/Picture/Picture.swift"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.location.line == 2)
            #expect(findings.first?.message.hasPrefix("[platform framework import] [I2]:") == true)
            #expect(findings.first?.message.contains("`Picture SwiftUI`") == true)
        }

        @Test
        func `an adapter target named for its framework is clean`() {
            #expect(
                `Lint.Rule Tests`.`platform framework import Tests`.findings(
                    "import UIKit",
                    file: "Sources/Picture UIKit/UIImage+Picture.swift"
                ).isEmpty
            )
            #expect(
                `Lint.Rule Tests`.`platform framework import Tests`.findings(
                    "import AVFoundation",
                    file: "Sources/Sound AV Foundation/Reader.swift"
                ).isEmpty
            )
            #expect(
                `Lint.Rule Tests`.`platform framework import Tests`.findings(
                    "import CloudKit",
                    file: "Sources/Store Cloud/Sync.swift"
                ).isEmpty
            )
        }
    }

    extension `Lint.Rule Tests`.`platform framework import Tests`.`Edge Case` {
        @Test
        func `an import inside if canImport is judged too`() {
            let findings = `Lint.Rule Tests`.`platform framework import Tests`.findings(
                "#if canImport(AppKit)\nimport AppKit\n#endif\n",
                file: "Sources/Picture/Picture.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `a compound framework name is suggested in words`() {
            let findings = `Lint.Rule Tests`.`platform framework import Tests`.findings(
                "import QuartzCore",
                file: "Sources/Clock Core/Clock.swift"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`Clock Quartz Core`") == true)
        }

        @Test
        func `a short stem does not name the framework`() {
            let findings = `Lint.Rule Tests`.`platform framework import Tests`.findings(
                "import UIKit",
                file: "Sources/Picture UI/View.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `Foundation and rule codes modules are not platform frameworks`() {
            #expect(
                `Lint.Rule Tests`.`platform framework import Tests`.findings(
                    "import Foundation\nimport Kernel",
                    file: "Sources/Picture/Picture.swift"
                ).isEmpty
            )
        }
    }
#endif
