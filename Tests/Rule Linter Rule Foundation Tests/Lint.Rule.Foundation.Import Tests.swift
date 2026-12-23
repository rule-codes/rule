#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Foundation

    enum `Lint.Rule Tests` {}

    extension `Lint.Rule Tests` {
        @Suite
        struct `foundation import Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`foundation import Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`foundation import`.observe(parsed, .warning).findings
        }

        @Suite struct `Foundation Integration carve-out` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
        @Suite struct `House convention soundness` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`foundation import Tests`.`House convention soundness` {
        @Test
        func `@_exported public import Foundation is flagged`() {
            let source = "@_exported public import Foundation"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `@_exported public import of every family member is flagged`() {
            for module in [
                "Foundation", "FoundationEssentials", "FoundationNetworking", "FoundationXML",
            ] {
                let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                    in: "@_exported public import \(module)"
                )
                #expect(
                    findings.count == 1,
                    "expected a finding for @_exported public import \(module)"
                )
            }
        }

        @Test
        func `an umbrella exports file in a SPACE-SEPARATED target directory is flagged`() {
            let source = """
                @_exported public import Foundation
                @_exported public import FoundationNetworking
                @_exported public import Time
                @_exported public import Binary
                """
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: source,
                file: "Sources/Products Live/exports.swift"
            )
            #expect(findings.count == 2)
        }

        @Test
        func `a space-separated MAIN target directory is not accidentally exempted`() {
            let source = "import Foundation"
            for path in [
                "Sources/Products Live/Client.swift",
                "Sources/Stripe Balance Types/Model.swift",
                "Sources/Products Live/exports.swift",
            ] {
                let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source, file: path)
                #expect(findings.count == 1, "expected a finding for \(path)")
            }
        }

        @Test
        func `an umbrella file mixing exempt and family imports flags only the family`() {
            let source = """
                @_exported public import Time
                @_exported public import HTML_Foundation
                @_exported public import FoundationXML
                """
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: source,
                file: "Sources/Products Live/exports.swift"
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`foundation import Tests`.Unit {
        @Test
        func `bare Foundation import is flagged`() {
            let source = "import Foundation"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "foundation import")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `FoundationEssentials import is flagged`() {
            let source = "import FoundationEssentials"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Foundation submodule import is flagged`() {
            let source = "import Foundation.NSURL"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Foundation alongside other imports flags only Foundation`() {
            let source = """
                import Time
                import Foundation
                import Binary
                """
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public import of Foundation is flagged`() {
            let source = "public import Foundation"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `FoundationNetworking import is flagged`() {
            let source = "import FoundationNetworking"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `exported import of FoundationNetworking is flagged`() {
            let source = "@_exported import FoundationNetworking"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `FoundationNetworking guarded by canImport is still flagged`() {
            let source = """
                #if canImport(FoundationNetworking)
                    import FoundationNetworking
                #endif
                """
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `FoundationXML import is flagged`() {
            let source = "import FoundationXML"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `every Foundation family member is flagged exactly once`() {
            let source = """
                import Foundation
                import FoundationEssentials
                import FoundationNetworking
                import FoundationXML
                """
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.count == 4)
        }
    }

    extension `Lint.Rule Tests`.`foundation import Tests`.`Edge Case` {
        @Test
        func `rule.codes atom imports are NOT flagged`() {
            let source = """
                import Time
                import Binary
                import Cardinal
                """
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Swift stdlib imports are NOT flagged`() {
            let source = """
                import Swift
                import Synchronization
                """
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `module with Foundation in name (not Foundation framework) is NOT flagged`() {
            let source = "import HTML_Foundation"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `empty source produces no findings`() {
            let source = ""
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `family name in a non-leading position is NOT flagged`() {
            let source = """
                import HTML_Foundation
                import Server_Foundation
                """
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a longer module name merely PREFIXED by a family member is NOT flagged`() {
            let source = """
                import FoundationNetworkingHelpers
                import FoundationalTypes
                """
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `FoundationNetworking submodule import is flagged`() {
            let source = "import FoundationNetworking.NSURLSession"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`foundation import Tests`.`Foundation Integration carve-out` {

        @Test
        func `Foundation import inside an FI target is NOT flagged`() {
            let source = "import Foundation"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: source,
                file: "Sources/JSON Foundation Integration/JSON.Foundation.Coder.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `every Foundation family member inside an FI target is NOT flagged`() {
            let source = """
                import Foundation
                public import Foundation
                @_exported import FoundationNetworking
                import FoundationXML
                """
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: source,
                file: "Sources/Structured Queries Foundation Integration/Bridge.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `FI target at the source-tree root (no Sources prefix) is NOT flagged`() {
            let source = "import Foundation"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: source,
                file: "JSON Foundation Integration/exports.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `Foundation import in a core target still fires`() {
            let source = "import Foundation"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: source,
                file: "Sources/JSON/JSON.Value.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `every detection shape in a core target still fires`() {
            let source = """
                import Foundation
                public import Foundation
                @_exported import FoundationNetworking
                import FoundationXML
                """
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: source,
                file: "Sources/JSON/Core.swift"
            )
            #expect(findings.count == 4)
        }

        @Test
        func `default test path (no directory) still fires`() {
            let source = "import Foundation"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `core target merely named with Foundation still fires`() {
            let source = "import Foundation"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: source,
                file: "Sources/HTML Foundation/Renderer.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `no-space prefix before Foundation Integration still fires`() {
            let source = "import Foundation"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: source,
                file: "Sources/XFoundation Integration/File.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `filename ending in Foundation Integration inside a core dir still fires`() {
            let source = "import Foundation"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: source,
                file: "Sources/JSON/My Foundation Integration.swift"
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`foundation import Tests`.`Foundation Integration carve-out` {

        @Test
        func `Foundation import in a test target is NOT flagged`() {
            let source = "import Foundation"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: source,
                file: "Tests/JSON Tests/JSON.Value Tests.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `the FI test target is NOT flagged`() {
            let source = "import Foundation"
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: source,
                file: "Tests/JSON Foundation Integration Tests/JSON.Foundation.Coder Tests.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `Experiments and Examples roots are NOT flagged`() {
            let source = "@_exported import FoundationNetworking"
            for path in [
                "Experiments/Spike/Probe.swift",
                "Examples/Demo/main.swift",
            ] {
                let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source, file: path)
                #expect(findings.isEmpty, "expected no finding for \(path)")
            }
        }

        @Test
        func `every detection shape in a main target still fires after scoping`() {
            let source = """
                import Foundation
                public import Foundation
                @_exported import FoundationNetworking
                import FoundationXML
                """
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: source,
                file: "Sources/JSON/Core.swift"
            )
            #expect(findings.count == 4)
        }

        @Test
        func `main-target dirs merely CONTAINING the root names still fire`() {
            let source = "import Foundation"
            for path in [
                "Sources/TestKit/Helper.swift",
                "Sources/Testing Support/Helper.swift",
                "Sources/JSON/Examples.swift",
                "Sources/JSON/Tests.swift",
            ] {
                let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source, file: path)
                #expect(findings.count == 1, "expected a finding for \(path)")
            }
        }

        @Test
        func `default no-directory path still fires after scoping`() {
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: "import Foundation")
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`foundation import Tests`.`Foundation Integration carve-out` {

        @Test
        func `a package manifest is NOT flagged`() {
            let source = """
                // swift-tools-version: 6.3.3
                import Foundation
                import PackageDescription
                """
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: source,
                file: "Package.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a version-specific manifest is NOT flagged`() {
            let source = "import Foundation"
            for path in ["Package@swift-6.0.swift", "Package@swift-5.9.swift"] {
                let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source, file: path)
                #expect(findings.isEmpty, "expected no finding for \(path)")
            }
        }

        @Test
        func `a nested package's manifest is NOT flagged`() {
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: "import Foundation",
                file: "Tests/Testing/Package.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `source files merely NAMED like a manifest still fire`() {
            let source = "import Foundation"
            for path in [
                "Sources/JSON/PackageInfo.swift",
                "Sources/JSON/MyPackage.swift",
                "Sources/Package/Registry.swift",
                "Sources/JSON/Package.Description.swift",
            ] {
                let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: source, file: path)
                #expect(findings.count == 1, "expected a finding for \(path)")
            }
        }

        @Test
        func `the manifest gate does not swallow the no-directory default`() {
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(in: "import Foundation")
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`foundation import Tests`.`Foundation Integration carve-out` {

        @Test
        func `Foundation import in a platform glue target is NOT flagged`() {
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: "import Foundation",
                file: "Sources/SQLite CloudKit/Sync.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `Foundation import in a target that is not platform glue is flagged`() {
            let findings = `Lint.Rule Tests`.`foundation import Tests`.findings(
                in: "import Foundation",
                file: "Sources/SQLite Cloud/Sync.swift"
            )
            #expect(findings.count == 1)
        }
    }
#endif
