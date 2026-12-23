#if Command
    package import Lint
    public import Lint_Place

    extension Lint {

        public enum Seam {}
    }

    extension Lint.Seam {

        package static let engines: Swift::Set<Swift::String> = ["SQLite", "SQLite_SQL", "GRDB", "ISO_9075_Call_Level_Interface"]

        package static let executors: Swift::Set<Swift::String> = ["SQLite", "GRDB", "ISO_9075_Call_Level_Interface"]

        package static let interfaces: Swift::Set<Swift::String> = ["SwiftUI", "AppKit", "UIKit"]

        package static let hostForbidden: Swift::Set<Swift::String> = [
            "SQL_Macros", "SQLite_SQL", "CSS", "HTML_CSS", "SVG", "SwiftUI", "AppKit", "UIKit",
        ]

        package static let platforms: Swift::Set<Swift::String> = [
            "PDFKit", "Vision", "FoundationModels", "CloudKit", "CryptoKit", "Security", "WebKit",
        ]

        package static let storage: Swift::Set<Swift::String> = [
            "SQL", "SQLite", "GRDB", "ISO_9075_Call_Level_Interface", "SQLiteData", "StructuredQueries", "StructuredQueriesSQLite",
        ]

        package static let unrelated: Swift::Set<Swift::String> = ["Command_Schema"]

        package static func isStorage(_ module: Swift::String) -> Swift::Bool {
            guard !unrelated.contains(module) else { return false }
            if storage.contains(module) { return true }
            if module.hasPrefix("SQL_") || module.hasPrefix("SQLite_") { return true }
            return module.hasSuffix("_SQL") || module.hasSuffix("_SQLite") || module.hasSuffix("_Schema") || module.hasSuffix("_Store")
        }

        package static func isDebug(_ entry: Lint.Source.Index.Import) -> Swift::Bool {
            entry.clauses.contains { $0.isConjunction && $0.identifiers.contains("DEBUG") }
        }
    }
#endif
