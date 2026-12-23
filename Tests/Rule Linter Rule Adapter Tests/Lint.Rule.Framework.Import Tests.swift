#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Adapter

    @Suite
    struct `Lint.Rule.Framework.Import Tests` {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
    }

    extension `Lint.Rule.Framework.Import Tests` {
        static func findings(_ source: Swift::String, file: Swift::String) -> [Diagnostic.Record] {
            Lint.Rule.`framework import`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
        }
    }

    extension `Lint.Rule.Framework.Import Tests`.Unit {
        @Test(arguments: [
            "import PDFKit",
            "public import Vision",
            "@_exported public import FoundationModels",
            "import struct PDFKit.PDFDocument",
            "@preconcurrency import CryptoKit",
            "import UniformTypeIdentifiers",
            "import OSLog",
            "import CloudKit",
        ])
        func `an Apple framework in a core target fires`(source: Swift::String) {
            #expect(`Lint.Rule.Framework.Import Tests`.findings(source, file: "Sources/Lector/Lector.swift").count == 1, "\(source)")
        }

        @Test(arguments: ["import Foundation", "import Dispatch", "import Observation", "import Synchronization", "import Lector"])
        func `a portable module does not fire`(source: Swift::String) {
            #expect(`Lint.Rule.Framework.Import Tests`.findings(source, file: "Sources/Lector/Lector.swift").isEmpty, "\(source)")
        }

        @Test(arguments: [
            ("import PDFKit", "Sources/Lector PDFKit/Lector.PDF+PDFKit.swift"),
            ("import Vision", "Sources/Lector Vision/Lector.Recognizer+Vision.swift"),
            ("import FoundationModels", "Sources/Lector FoundationModels/Lector.Model+FoundationModels.swift"),
            ("import FoundationModels", "Sources/Lookout FoundationModels/Explainer.swift"),
            ("import WebKit", "Sources/Almanac WebKit/Browser.swift"),
            ("import CloudKit", "Sources/Almanac CloudKit/Sync.swift"),
            ("import WebKit", "Tests/Almanac WebKit Tests/Browser Tests.swift"),
            ("import CloudKit", "Tests/Almanac CloudKit Tests/Sync Tests.swift"),
            ("import CloudKit", "Sources/SQLite CloudKit/SyncEngine.swift"),
            ("import AppKit", "Sources/Orchard AppKit/Panel.swift"),
            ("import SwiftUI", "Sources/Orchard SwiftUI/Organizer.View.swift"),
        ])
        func `an adapter imports its own framework`(source: Swift::String, file: Swift::String) {
            #expect(`Lint.Rule.Framework.Import Tests`.findings(source, file: file).isEmpty, "\(file)")
        }

        @Test(arguments: [
            ("import CoreGraphics", "Sources/Lector PDFKit/Lector.PDF+PDFKit.swift"),
            ("import AppKit", "Sources/Lector PDFKit/Lector.PDF+PDFKit.swift"),
            ("import PDFKit", "Sources/Almanac SwiftUI/Retrieval.View.Preview.swift"),
            ("import VisionKit", "Sources/Almanac SwiftUI/Inventory.View.swift"),
            ("import CoreSpotlight", "Sources/Almanac AppIntents/Assistant.swift"),
        ])
        func `an adapter imports a companion of its framework`(source: Swift::String, file: Swift::String) {
            #expect(`Lint.Rule.Framework.Import Tests`.findings(source, file: file).isEmpty, "\(file)")
        }
    }

    extension `Lint.Rule.Framework.Import Tests`.`Edge Case` {
        @Test
        func `an import inside a conditional fires`() {
            let source = "#if os(macOS)\nimport PDFKit\n#endif"
            #expect(`Lint.Rule.Framework.Import Tests`.findings(source, file: "Sources/Lector/Lector.swift").count == 1)
        }

        @Test
        func `an adapter's test target counts as the adapter`() {
            #expect(`Lint.Rule.Framework.Import Tests`.findings("import PDFKit", file: "Tests/Lector PDFKit Tests/Lector.PDF Tests.swift").isEmpty)
        }

        @Test
        func `a core test target does not count as an adapter`() {
            #expect(`Lint.Rule.Framework.Import Tests`.findings("import PDFKit", file: "Tests/Lector Tests/Lector Tests.swift").count == 1)
        }

        @Test(arguments: ["Sources/Lector PDFKitty/Lector.swift", "Sources/PDFKit Lector/Lector.swift", "Sources/PDFKit/Lector.swift"])
        func `near miss: a name that is not '<owner> PDFKit' fires`(file: Swift::String) {
            #expect(`Lint.Rule.Framework.Import Tests`.findings("import PDFKit", file: file).count == 1, "\(file)")
        }

        @Test(arguments: ["main.swift", "Lector.swift", "Package.swift"])
        func `a bare filename fires`(file: Swift::String) {
            #expect(`Lint.Rule.Framework.Import Tests`.findings("import PDFKit", file: file).count == 1, "\(file)")
        }

        @Test
        func `a host imports presentation frameworks only`() {
            #expect(`Lint.Rule.Framework.Import Tests`.findings("import SwiftUI\nimport AppKit", file: "Hosts/Orchard/Orchard/OrchardApp.swift").isEmpty)
            #expect(`Lint.Rule.Framework.Import Tests`.findings("import PDFKit", file: "Hosts/Orchard/Orchard/OrchardApp.swift").count == 1)
        }

        @Test
        func `the message names the adapter that may import it`() {
            let message = `Lint.Rule.Framework.Import Tests`.findings("import PDFKit", file: "Sources/Lector/Lector.swift").first?.message ?? ""
            #expect(message.contains("PDFKit") && message.contains("'… PDFKit'"))
        }
    }

    extension `Lint.Rule.Framework.Import Tests`.Integration {
        @Test
        func `controls hold`() {
            let outcomes = Lint.Rule.`framework import`.outcomes()
            #expect(outcomes.contains { $0.expected.count > 0 })
            #expect(outcomes.contains { $0.expected.count == 0 })
            for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
        }
    }
#endif
