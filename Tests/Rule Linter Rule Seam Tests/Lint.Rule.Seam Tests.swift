#if Command
    import Lint
    import Lint_Place
    import Path
    import Lint_Rule_Test_Support
    import SwiftParser
    import Testing

    @testable import Rule_Linter_Rule_Seam

    @Suite
    struct `Lint.Rule.Seam Tests` {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
    }

    extension `Lint.Rule.Seam Tests` {
        static func observation(
            _ rule: Lint.Rule,
            manifest: Swift::String,
            files: [Swift::String: Swift::String]
        ) -> Lint.Rule.Observation {
            var index = Lint.Source.Index.collect(from: Parser.parse(source: manifest), path: "Package.swift")
            for (path, source) in files {
                index.merge(.collect(from: Parser.parse(source: source), path: Path::Path(stringLiteral: path)))
            }
            return rule.observe(Lint.Source.parsed(from: manifest, file: "Package.swift", index: index), .warning)
        }

        static func findings(
            _ rule: Lint.Rule,
            manifest: Swift::String,
            files: [Swift::String: Swift::String]
        ) -> [Diagnostic.Record] {
            observation(rule, manifest: manifest, files: files).findings
        }

        static let family = #"""
            let package = Package(
                name: "dossier",
                targets: [
                    .target(name: "Dossier"),
                    .target(name: "Dossier Naming"),
                    .target(name: "Dossier SQL", dependencies: [.target(name: "Dossier")]),
                    .target(name: "Dossier Store"),
                    .target(name: "Dossier Feature"),
                    .target(name: "Dossier SwiftUI"),
                    .target(name: "Dossier Command"),
                    .target(name: "Dossier MCP"),
                    .target(name: "Dossier Server"),
                    .target(name: "Dossier Test Support"),
                    .executableTarget(name: "Dossier CLI"),
                    .executableTarget(name: "Dossier Tool", path: "Sources/Tool/Portable"),
                    .testTarget(name: "Dossier Tests"),
                ]
            )
            """#
    }

    extension `Lint.Rule.Seam Tests`.Unit {
        static func core(_ source: Swift::String, target: Swift::String = "Dossier") -> [Diagnostic.Record] {
            `Lint.Rule.Seam Tests`.findings(
                .`core seam`,
                manifest: `Lint.Rule.Seam Tests`.family,
                files: ["Sources/\(target)/File.swift": source]
            )
        }

        @Test(arguments: [
            "import SQLite", "public import SQLite_SQL", "import GRDB", "public import ISO_9075_Call_Level_Interface",
            "import SwiftUI", "import AppKit", "import UIKit", "import PDFKit", "import Vision", "import FoundationModels",
            "import CloudKit", "import CryptoKit", "import Security", "import WebKit", "import struct PDFKit.PDFDocument",
        ])
        func `a core imports no engine, UI or platform framework`(source: Swift::String) {
            #expect(Self.core(source).count == 1, "\(source)")
        }

        @Test(arguments: ["import Foundation", "import Dependencies", "import SQL", "import Dossier_Naming", "import Observation"])
        func `a core imports anything else`(source: Swift::String) {
            #expect(Self.core(source).isEmpty, "\(source)")
        }

        @Test(arguments: ["Dossier Naming", "Dossier Store", "Dossier Server", "Dossier Test Support"])
        func `another target of the package is no core`(target: Swift::String) {
            #expect(Self.core("import SQLite", target: target).isEmpty, "\(target)")
        }

        @Test(arguments: [
            ("swift-spindles", "Spindles"),
            ("Almanac", "Almanac"),
            ("orchard", "Orchard"),
        ])
        func `a target with the package's own name is a core`(package: Swift::String, target: Swift::String) {
            let manifest = #"let package = Package(name: "\#(package)", targets: [.target(name: "\#(target)")])"#
            let found = `Lint.Rule.Seam Tests`.findings(.`core seam`, manifest: manifest, files: ["Sources/\(target)/File.swift": "import AppKit"])
            #expect(found.count == 1, "\(package)")
        }

        @Test
        func `an executable with the package's name is no core`() {
            let manifest = #"let package = Package(name: "tool", targets: [.executableTarget(name: "Tool")])"#
            #expect(`Lint.Rule.Seam Tests`.findings(.`core seam`, manifest: manifest, files: ["Sources/Tool/main.swift": "import AppKit"]).isEmpty)
        }

        @Test
        func `a target that merely resembles the package's name is no core`() {
            let manifest = #"let package = Package(name: "orchard-cli", targets: [.target(name: "Orchard CLI")])"#
            #expect(`Lint.Rule.Seam Tests`.findings(.`core seam`, manifest: manifest, files: ["Sources/Orchard CLI/File.swift": "import AppKit"]).isEmpty)
        }

        @Test
        func `a finding sits at the import, in the file that holds it, with what to do`() {
            let finding = Self.core("import Foundation\npublic import SQLite").first
            #expect(finding?.location.file.path == "Sources/Dossier/File.swift")
            #expect(finding.map { "\($0.location.line)" } == "2")
            #expect(finding?.identifier == "core seam")
            #expect(finding?.message.contains("Fix:") == true)
        }
    }

    extension `Lint.Rule.Seam Tests`.Unit {
        static func sql(_ source: Swift::String, target: Swift::String = "Dossier SQL") -> [Diagnostic.Record] {
            `Lint.Rule.Seam Tests`.findings(
                .`sql seam`,
                manifest: `Lint.Rule.Seam Tests`.family,
                files: ["Sources/\(target)/File.swift": source]
            )
        }

        @Test(arguments: ["public import SQLite", "import GRDB", "import ISO_9075_Call_Level_Interface"])
        func `a SQL target imports no engine that executes`(source: Swift::String) {
            #expect(Self.sql(source).count == 1, "\(source)")
        }

        @Test(arguments: ["public import SQLite_SQL", "public import SQL", "import SQL_Macros", "public import Dossier"])
        func `a SQL target imports SQLite's dialect and the builders`(source: Swift::String) {
            #expect(Self.sql(source).isEmpty, "\(source)")
        }

        @Test
        func `the Store target may import the engine`() {
            #expect(Self.sql("import SQLite", target: "Dossier Store").isEmpty)
        }
    }

    extension `Lint.Rule.Seam Tests`.Unit {
        static func presentation(_ source: Swift::String, file: Swift::String) -> [Diagnostic.Record] {
            `Lint.Rule.Seam Tests`.findings(.`presentation seam`, manifest: `Lint.Rule.Seam Tests`.family, files: [file: source])
        }

        @Test(arguments: [
            "Sources/Dossier Feature/File.swift", "Sources/Dossier SwiftUI/File.swift", "Sources/Dossier Command/File.swift",
            "Sources/Dossier MCP/File.swift", "Sources/Dossier CLI/main.swift", "Sources/Tool/Portable/main.swift",
            "Hosts/Share/ShareViewController.swift",
        ])
        func `presentation targets and hosts import no storage`(file: Swift::String) {
            #expect(Self.presentation("import Dossier_Store\nimport Dossier_SQL\nimport Dossier_Schema\nimport SQL\nimport SQLite", file: file).count == 5, "\(file)")
        }

        @Test(arguments: ["Sources/Dossier Server/File.swift", "Sources/Dossier Store/File.swift", "Sources/Dossier/File.swift", "Tests/Dossier Tests/File.swift"])
        func `other targets are not presentation`(file: Swift::String) {
            #expect(Self.presentation("import Dossier_Store", file: file).isEmpty, "\(file)")
        }

        @Test(arguments: ["import Command_Schema", "import Dossier", "import Dependencies", "import Dossier_Live"])
        func `other modules are not storage`(source: Swift::String) {
            #expect(Self.presentation(source, file: "Sources/Dossier Command/File.swift").isEmpty, "\(source)")
        }

        @Test(arguments: ["#if DEBUG\nimport Dossier_SQLite\n#endif", "#if DEBUG && os(macOS)\nimport SQLite\n#endif"])
        func `an import that only DEBUG compiles is a fixture's`(source: Swift::String) {
            #expect(Self.presentation(source, file: "Hosts/Almanac/App.swift").isEmpty)
        }

        @Test(arguments: [
            "#if !DEBUG\nimport SQLite\n#endif",
            "#if DEBUG\n#else\nimport SQLite\n#endif",
            "#if DEBUG || FIXTURE\nimport SQLite\n#endif",
            "#if os(macOS)\nimport SQLite\n#endif",
        ])
        func `an import outside DEBUG alone still fires`(source: Swift::String) {
            #expect(Self.presentation(source, file: "Hosts/Almanac/App.swift").count == 1, "\(source)")
        }
    }

    extension `Lint.Rule.Seam Tests`.Unit {
        static func server(_ source: Swift::String, target: Swift::String = "Dossier Server") -> [Diagnostic.Record] {
            `Lint.Rule.Seam Tests`.findings(
                .`server seam`,
                manifest: `Lint.Rule.Seam Tests`.family,
                files: ["Sources/\(target)/File.swift": source]
            )
        }

        @Test(arguments: ["import SwiftUI", "import AppKit", "import UIKit"])
        func `a server's composition has no UI`(source: Swift::String) {
            #expect(Self.server(source).count == 1, "\(source)")
        }

        @Test(arguments: ["import Dossier_Store", "import SQLite", "import PDFKit", "import Foundation"])
        func `a server's composition imports what it composes`(source: Swift::String) {
            #expect(Self.server(source).isEmpty, "\(source)")
        }

        @Test
        func `a view target may import SwiftUI`() {
            #expect(Self.server("import SwiftUI", target: "Dossier SwiftUI").isEmpty)
        }
    }

    extension `Lint.Rule.Seam Tests`.Unit {
        static let contract: Swift::String = "public protocol Interface {}"

        static func connection(
            _ source: Swift::String,
            file: Swift::String = "Sources/Dossier Store/File.swift",
            contract: Swift::Bool = true
        ) -> [Diagnostic.Record] {
            var index = Lint.Source.Index.collect(from: Parser.parse(source: source), path: Path::Path(stringLiteral: file))
            if contract { index.merge(.collect(from: Parser.parse(source: Self.contract), path: "Sources/Dossier/Desk.swift")) }
            return Lint.Rule.`store connection seam`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file), index: index), .warning).findings
        }

        @Test(arguments: [
            "extension Scope { public func excludedFiles(_ db: SQLite.Connection) throws -> Set<Int> { [] } }",
            "extension Letter { public static func follow(_ database: SQLite.Database) async throws {} }",
            "public extension Letter { func follow(_ database: SQLite.Database) {} }",
            "public struct Link { public func run(_ db: SQLite.Connection) throws {} }",
            "extension Letter { public static func read(_ database: SQLite.Database) async throws -> Self { Self() } }",
            "extension Pool { public func with(_ work: (SQLite.Connection) -> Void) {} }",
            "extension Retrievals { public static func other(_ database: SQLite.Database) -> Other { Other() } }",
        ])
        func `a public function that takes the database fires`(source: Swift::String) {
            #expect(Self.connection(source).count == 1, "\(source)")
        }

        @Test(arguments: [
            "extension Desk { public static func sqlite(_ database: SQLite.Database) -> Self { Self() } }",
            "extension Desk { public static func database(_ database: SQLite.Database, id: Int) -> Self { Self() } }",
            "extension Retrievals { public static func sqlite(_ database: SQLite.Database) -> Retrievals { Retrievals() } }",
            "extension Almanac.Retrievals { public static func sqlite(_ database: SQLite.Database) -> Retrievals { Retrievals() } }",
            "extension Store { public static func migrate(_ database: SQLite.Database) throws {} }",
            "extension Store { public static func open(_ database: SQLite.Database) throws {} }",
            "extension Store { public static func open(_ url: URL) throws -> SQLite.Database { fatalError() } }",
            "extension Store { func rows(_ db: SQLite.Connection) throws {} }",
            "extension Store { package func rows(_ db: SQLite.Connection) throws {} }",
            "struct Link { public func run(_ db: SQLite.Connection) throws {} }",
            "public struct Files: FetchKeyRequest { public func fetch(_ db: SQLite.Connection) throws -> Int { 0 } }",
            "public struct Recording: SQLite.Transaction { public func run(_ db: SQLite.Connection) throws {} }",
            "extension Access { public static func sqlite(_ database: SQLite.Database, id: Int) throws(Access.Error) -> Self { Self() } }",
            "extension Store { public func rows(_ connection: Network.Connection) {} }",
        ])
        func `the seam's own functions and everything else do not fire`(source: Swift::String) {
            #expect(Self.connection(source).isEmpty, "\(source)")
        }

        @Test
        func `a package with no contract has no seam to go around`() {
            let source = "extension Ruling { public static func all(_ database: SQLite.Database) -> [Self] { [] } }"
            #expect(Self.connection(source, contract: false).isEmpty)
        }

        @Test(arguments: ["Sources/Dossier SQL/File.swift", "Sources/Dossier/File.swift", "Tests/Dossier Store Tests/File.swift", "Sources/Dossier SQLite/File.swift"])
        func `only a package's Store target is judged`(file: Swift::String) {
            let source = "extension Scope { public func rows(_ db: SQLite.Connection) {} }"
            #expect(Self.connection(source, file: file).isEmpty, "\(file)")
        }
    }

    extension `Lint.Rule.Seam Tests`.`Edge Case` {
        @Test
        func `the manifest says the name, the targets, the executables and the paths`() {
            let manifest = Lint.Seam.Manifest.read(
                Parser.parse(
                    source: #"""
                        let package = Package(
                            name: "lector",
                            products: [.executable(name: "lector", targets: ["Lector Tool"])],
                            targets: [
                                .target(name: "Lector", dependencies: [.product(name: "Other", package: "other")]),
                                .target(name: "Lector Tool", path: "Sources/Tool"),
                                .target(name: "Lector Tool Sub", path: "Sources/Tool/Sub"),
                                .testTarget(name: "Lector Tests"),
                            ]
                        )
                        """#
                )
            )
            #expect(manifest.name == "lector")
            #expect(Lint.Seam.Manifest.targets(of: manifest) == ["Lector", "Lector Tool", "Lector Tool Sub"])
            #expect(manifest.executables == ["Lector Tool"])
            #expect(Lint.Seam.Manifest.target(of: "Sources/Tool/main.swift", in: manifest) == "Lector Tool")
            #expect(Lint.Seam.Manifest.target(of: "Sources/Tool/Sub/File.swift", in: manifest) == "Lector Tool Sub")
            #expect(Lint.Seam.Manifest.target(of: "Sources/Lector/File.swift", in: manifest) == "Lector")
            #expect(Lint.Seam.Manifest.target(of: "Sources/Lectors/File.swift", in: manifest) == nil)
            #expect(Lint.Seam.Manifest.target(of: "Tests/Lector Tests/File.swift", in: manifest) == nil)
            #expect(Lint.Seam.Manifest.target(of: "Sources/Lector Tool/Darwin/main.swift", in: manifest) == "Lector Tool")
        }

        @Test
        func `a target the manifest computes is unmeasured, never clean`() {
            let observation = `Lint.Rule.Seam Tests`.observation(
                .`core seam`,
                manifest: #"let package = Package(name: "x", targets: [.target(name: .cssTheming)])"#,
                files: [:]
            )
            #expect(observation.coverage != .measured)
        }

        @Test
        func `a file outside the manifest is out of the rule's reach`() {
            let observation = Lint.Rule.`core seam`.observe(Lint.Source.parsed(from: "import SQLite", file: "Sources/Dossier/File.swift"), .warning)
            #expect(observation.applicability == .inapplicable)
            #expect(observation.findings.isEmpty)
        }
    }

    extension `Lint.Rule.Seam Tests`.Integration {
        @Test(arguments: [
            Lint.Rule.`core seam`, .`sql seam`, .`presentation seam`, .`server seam`, .`store connection seam`, .`target role`,
            .`host boundary`, .`product edge`, .`dependencies import`,
        ])
        func `controls fire and stay quiet`(rule: Lint.Rule) {
            let outcomes = rule.outcomes()
            #expect(outcomes.contains { $0.expected.count > 0 })
            #expect(outcomes.contains { $0.expected.count == 0 })
            for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
        }
    }

    extension `Lint.Rule.Seam Tests`.Unit {
        static func manifest(_ source: Swift::String) -> Lint.Seam.Manifest {
            Lint.Seam.Manifest.read(Parser.parse(source: source))
        }

        @Test(arguments: [
            ("acme.books", "Acme Books"),
            ("acme-books-server", "Acme Books"),
            ("acme-books-film", "Acme Books"),
            ("almanac-app", "Almanac"),
            ("swift-feature", "Feature"),
            ("acme-books-cli", "Acme Books"),
            ("acme-books-cli-app", "Acme Books"),
            ("nl.acme.books-cli", "Nl Acme Books"),
        ])
        func `a manifest's name without its leaf words gives its product`(name: Swift::String, product: Swift::String) {
            let manifest = Self.manifest(#"let package = Package(name: "\#(name)")"#)
            #expect(Lint.Seam.Role.product(of: manifest) == product, "\(name)")
        }

        @Test
        func `a leaf is nested in the repository or builds on its root by the path ..`() {
            let named = #"let package = Package(name: "almanac-app")"#
            let pathed = #"let package = Package(name: "almanac-app", dependencies: [.package(name: "almanac", path: "..")])"#
            #expect(!Lint.Seam.Role.isLeaf(Self.manifest(named)))
            #expect(Lint.Seam.Role.isLeaf(Self.manifest(pathed)))
            #expect(Lint.Seam.Role.isLeaf(Lint.Seam.Manifest.read(Parser.parse(source: named), nested: true)))
        }

        @Test
        func `a target named in another's dependencies keeps its own dependencies`() {
            let manifest = Self.manifest(
                #"""
                let package = Package(
                    name: "dossier",
                    dependencies: [.package(url: "https://github.com/acme/lector.git", branch: "main"), .package(name: "dossier-root", path: "..")],
                    targets: [
                        .target(name: "Dossier", dependencies: [.product(name: "Lector", package: "lector")]),
                        .target(name: "Dossier Feature", dependencies: [.target(name: "Dossier"), "Dossier Words"]),
                        .testTarget(name: "Dossier Tests", dependencies: ["Dossier"]),
                    ]
                )
                """#
            )
            #expect(manifest.dependencies["Dossier"]?.map(\.name) == ["Lector"])
            #expect(manifest.dependencies["Dossier"]?.map(\.package) == ["lector"])
            #expect(manifest.dependencies["Dossier Feature"]?.map(\.name) == ["Dossier", "Dossier Words"])
            #expect(manifest.tests == ["Dossier Tests"])
            #expect(manifest.libraries == ["Dossier", "Dossier Feature"])
            #expect(manifest.packages.map(\.identity) == ["lector", "dossier-root"])
            #expect(manifest.packages.map { $0.path != nil } == [false, true])
        }

        @Test(arguments: [
            ("Feature", "", true), ("Feature", "Words", true), ("Feature", "Dependency", true), ("Feature", "Inbox Feature", true),
            ("Feature", "Store", false), ("Feature", "Mail", false), ("Feature", "Remote", false), ("Feature", "SwiftUI", false),
            ("SwiftUI", "Feature", true), ("SwiftUI", "Store", false), ("SwiftUI", "Test Support", false),
            ("SwiftUI", "View", true), ("Feature", "View", true), ("View", "", true), ("View", "Words", true),
            ("View", "Store", false), ("View", "Feature", false), ("View", "HTML", false),
            ("Schema", "", false), ("Schema", "SQL", false), ("Schema", "Store", false), ("Schema", "Words", true),
            ("Mail", "Store", false), ("Mail", "", true),
            ("Store", "SQL", true), ("Store", "Feature", false), ("Store", "App", false),
            ("App", "Store", true), ("Server", "Store", true),
        ])
        func `a role admits the roles L1 and L7 allow`(role: Swift::String, used: Swift::String, admitted: Swift::Bool) {
            #expect(Lint.Seam.Role.admits(role, used) == admitted, "\(role) → \(used)")
        }
    }

    extension `Lint.Rule.Seam Tests`.`Edge Case` {
        @Test
        func `a target that differs from the title-cased name only in case opens with the product's name`() {
            let manifest = #"let package = Package(name: "law-of-the-sea", targets: [.target(name: "Law of the Sea"), .target(name: "Law of the Sea Store")])"#
            #expect(`Lint.Rule.Seam Tests`.findings(.`target role`, manifest: manifest, files: [:]).isEmpty)
        }

        @Test
        func `an instance keeps its code in upper case`() {
            #expect(Lint.Seam.Role.role(of: "Nl Acme Books", product: "NL Acme Books") == nil)
            #expect(Lint.Seam.Role.role(of: "NL acme books Words", product: "NL Acme Books") == "Words")
        }

        @Test
        func `a store's install is a lifecycle seam`() {
            let manifest = `Lint.Rule.Seam Tests`.family
            let source = "public func install(_ values: [Int], into database: SQLite.Database) throws {}"
            let files = ["Sources/Dossier Store/Install.swift": source, "Sources/Dossier/File.swift": "public protocol Interface {}"]
            var index = Lint.Source.Index.collect(from: Parser.parse(source: manifest), path: "Package.swift")
            for (path, text) in files {
                index.merge(.collect(from: Parser.parse(source: text), path: Path::Path(stringLiteral: path)))
            }
            let parsed = Lint.Source.parsed(from: source, file: "Sources/Dossier Store/Install.swift", index: index)
            #expect(Lint.Rule.`store connection seam`.observe(parsed, .warning).findings.isEmpty)
        }
    }
#endif
