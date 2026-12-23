#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Adapter

    @Suite
    struct `Lint.Rule.Owned.API Tests` {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
    }

    extension `Lint.Rule.Owned.API Tests` {
        static func findings(_ source: Swift::String, file: Swift::String = "Sources/Almanac SQLite/Originals.swift") -> [Diagnostic.Record] {
            Lint.Rule.`owned api`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
        }
    }

    extension `Lint.Rule.Owned.API Tests`.Unit {
        @Test(arguments: [
            "let files = FileManager.default",
            "try FileManager.default.moveItem(at: a, to: b)",
            "let coordinator = NSFileCoordinator()",
            "let versions = NSFileVersion.unresolvedConflictVersionsOfItem(at: url)",
            "let query = NSMetadataQuery()",
            "let scoped = url.startAccessingSecurityScopedResource()",
            "url.stopAccessingSecurityScopedResource()",
            "let bookmark = try url.bookmarkData()",
            "let url = try URL(resolvingBookmarkData: data, bookmarkDataIsStale: &stale)",
            "try manager.startDownloadingUbiquitousItem(at: url)",
            "let bytes = try Data(contentsOf: url)",
            "let bytes = try Data.init(contentsOf: url)",
            "let state = ProcessInfo.processInfo.thermalState",
            "let low = ProcessInfo.processInfo.isLowPowerModeEnabled",
            "let activity = ProcessInfo.processInfo.beginActivity(options: [], reason: \"\")",
            "let document = PDFDocument(data: data)",
            "let page = PDFPage(image: image)",
            "let object = try JSONSerialization.jsonObject(with: data)",
        ])
        func `each owned name fires outside its owner`(source: Swift::String) {
            #expect(`Lint.Rule.Owned.API Tests`.findings(source).count == 1, "\(source)")
        }

        @Test(arguments: [
            ("let files = FileManager.default", "Sources/File System Foundation Integration/File.Ubiquitous.swift"),
            ("let bytes = try Data(contentsOf: url)", "Sources/Paths Foundation Integration/Path+Foundation.URL.swift"),
            ("let state = ProcessInfo.processInfo.thermalState", "Sources/Lector Darwin/Lector.Queue.Power+Darwin.swift"),
            ("let page = PDFPage(image: image)", "Sources/Lector PDFKit/Lector.PDF+PDFKit.swift"),
        ])
        func `the owner may use it`(source: Swift::String, file: Swift::String) {
            #expect(`Lint.Rule.Owned.API Tests`.findings(source, file: file).isEmpty, "\(file)")
        }

        @Test
        func `no target owns JSONSerialization`() {
            #expect(`Lint.Rule.Owned.API Tests`.findings("let o = try JSONSerialization.jsonObject(with: d)", file: "Sources/X Foundation Integration/X.swift").count == 1)
        }
    }

    extension `Lint.Rule.Owned.API Tests`.`Edge Case` {
        @Test
        func `a qualified name counts once`() {
            #expect(`Lint.Rule.Owned.API Tests`.findings("try Foundation.FileManager.default.removeItem(at: url)").count == 1)
        }

        @Test
        func `a type alias fires at its declaration`() {
            #expect(`Lint.Rule.Owned.API Tests`.findings("typealias Files = FileManager").count == 1)
        }

        @Test
        func `comments and strings do not fire`() {
            #expect(`Lint.Rule.Owned.API Tests`.findings("// FileManager\nlet name = \"FileManager\"\n/// thermalState").isEmpty)
        }

        @Test(arguments: ["let m = File.Manager()", "let d = Data(count: 4)", "let d = Data(contentsOfFile: path)", "let x = document.contentsOf"])
        func `near misses do not fire`(source: Swift::String) {
            #expect(`Lint.Rule.Owned.API Tests`.findings(source).isEmpty, "\(source)")
        }

        @Test(arguments: ["Sources/Orchard Foundation Integrationx/X.swift", "Sources/Lector Darwinian/X.swift", "Sources/Foundation Integration/X.swift"])
        func `near miss: an owner suffix that is not a whole word fires`(file: Swift::String) {
            let source = "let files = FileManager.default\nlet state = ProcessInfo.processInfo.thermalState"
            #expect(`Lint.Rule.Owned.API Tests`.findings(source, file: file).count == 2, "\(file)")
        }

        @Test
        func `test targets are not checked`() {
            #expect(`Lint.Rule.Owned.API Tests`.findings("let files = FileManager.default", file: "Tests/Almanac Tests/Originals Tests.swift").isEmpty)
        }

        @Test(arguments: ["main.swift", "Hosts/Orchard/Orchard/OrchardApp.swift"])
        func `a file outside any target fires`(file: Swift::String) {
            #expect(`Lint.Rule.Owned.API Tests`.findings("let files = FileManager.default", file: file).count == 1, "\(file)")
        }
    }

    extension `Lint.Rule.Owned.API Tests`.Integration {
        @Test
        func `controls hold`() {
            let outcomes = Lint.Rule.`owned api`.outcomes()
            #expect(outcomes.contains { $0.expected.count > 0 })
            #expect(outcomes.contains { $0.expected.count == 0 })
            for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
        }
    }
#endif
