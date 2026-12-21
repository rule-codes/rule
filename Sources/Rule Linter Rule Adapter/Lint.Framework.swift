public import Lint
internal import Linter_Rule_Scope
internal import Rule_Linter_Rule_Seam
internal import SwiftSyntax

extension Lint {

    public enum Framework {}
}

extension Lint.Framework {

    package static let apple: Swift::Set<Swift::String> = [
        "ActivityKit", "AppIntents", "AppKit", "AVFoundation", "BackgroundTasks", "CloudKit", "Combine", "Contacts",
        "CoreData", "CoreGraphics", "CoreImage", "CoreLocation", "CoreServices", "CoreSpotlight", "CoreText",
        "CoreTransferable", "CryptoKit", "EventKit", "FoundationModels", "ImageIO", "LocalAuthentication", "MapKit",
        "MetricKit", "Network", "OSLog", "os", "PDFKit", "Photos", "PhotosUI", "Quartz", "QuickLook",
        "QuickLookThumbnailing", "Security", "ServiceManagement", "StoreKit", "SwiftData", "SwiftUI", "UIKit",
        "UniformTypeIdentifiers", "UserNotifications", "Vision", "VisionKit", "WebKit", "WidgetKit",
    ]

    package static let interfaces: Swift::Set<Swift::String> = ["AppKit", "UIKit"]

    package static let companions: [Swift::String: Swift::Set<Swift::String>] = [
        "PDFKit": ["AppKit", "CoreGraphics", "UIKit"],
        "Vision": ["CoreGraphics", "CoreImage", "ImageIO"],
        "WebKit": ["AppKit", "Network", "SwiftUI", "UIKit"],
        "SwiftUI": [
            "AppIntents", "AppKit", "CoreTransferable", "PDFKit", "Quartz", "QuickLook", "UIKit",
            "UniformTypeIdentifiers", "VisionKit",
        ],
        "AppKit": ["CoreGraphics", "ServiceManagement", "UniformTypeIdentifiers"],
        "UIKit": ["CoreGraphics", "UniformTypeIdentifiers"],
        "AppIntents": ["CoreSpotlight"],
        "CoreGraphics": ["CoreText", "ImageIO", "UniformTypeIdentifiers"],
        "AVFoundation": ["CoreGraphics"],
    ]

    package static let host: Swift::Set<Swift::String> = [
        "AppIntents", "AppKit", "BackgroundTasks", "CoreSpotlight", "ServiceManagement", "SwiftUI", "UIKit",
        "UniformTypeIdentifiers", "UserNotifications",
    ]

    package static func admits(_ module: Swift::String, at path: Lint.Source.Path) -> Swift::Bool {
        guard apple.contains(module) else { return true }
        let directories = path.underlying.split(separator: "/", omittingEmptySubsequences: true).dropLast()
        if directories.first == "Hosts" { return host.contains(module) }
        guard let target = Lint.Framework.target(of: path) else { return false }
        let words = target.split(separator: " ").map(Swift::String.init)
        guard words.count > 1, let adapter = words.last else { return false }
        if adapter == module { return true }
        return companions[adapter]?.contains(module) ?? false
    }

    package static func isGlue(at path: Lint.Source.Path) -> Swift::Bool {
        guard let target = Lint.Framework.target(of: path) else { return false }
        if apple.contains(target) { return true }
        let words = target.split(separator: " ").map(Swift::String.init)
        guard words.count > 1, let adapter = words.last else { return false }
        return apple.contains(adapter)
    }

    package static func target(of path: Lint.Source.Path) -> Swift::String? {
        let components = path.underlying.split(separator: "/", omittingEmptySubsequences: true)
        let directories = components.dropLast()
        guard let anchor = directories.firstIndex(where: { $0 == "Sources" || $0 == "Tests" }) else { return nil }
        let index = directories.index(after: anchor)
        guard index < directories.endIndex else { return nil }
        let name = Swift::String(directories[index])
        guard directories[anchor] == "Tests", name.hasSuffix(" Tests") else { return name }
        return Swift::String(name.dropLast(" Tests".count))
    }
}

extension Lint.Framework {
    package static func isBehindInterface(_ module: Swift::String) -> Swift::Bool {
        if ["SQLite", "GRDB", "SQLiteData", "StructuredQueries", "StructuredQueriesSQLite"].contains(module) { return true }
        guard let last = module.split(separator: "_").last.map(Swift::String.init), module.contains("_") else { return false }
        return ["SQLite", "Schema", "SQL", "Store"].contains(last) || (apple.contains(last) && last != "SwiftUI")
    }
}

extension Lint.Framework {

    package static let layers = Lint.Rule.measured { source, severity in
        guard let target = Lint.Scope.Target.name(of: source.path) else { return [] }
        let presentation = target.hasSuffix(" Feature") || target.hasSuffix(" SwiftUI")
        let adapter = target.split(separator: " ").last.map { Lint.Framework.apple.contains(Swift::String($0)) } ?? false
        guard presentation || (adapter && target.contains(" ")) else { return [] }
        return Lint.Syntax.collect(ImportDeclSyntax.self, in: source.tree).compactMap { node -> Diagnostic.Record? in
            guard let module = node.path.first?.name.text,
                presentation ? Lint.Framework.isBehindInterface(module) : module.hasSuffix("_Store")
            else { return nil }
            return source.record(
                at: node,
                severity: severity,
                identifier: "layer import",
                message: "[layer import] [L1] [L7]: `\(module)` is imported by \(target). This rule checks a Feature or "
                    + "SwiftUI target's imports for the database (swift-sqlite, GRDB, a `… Store`, `… SQLite`, "
                    + "`… Schema` or `… SQL` target) and Apple framework adapters, and an adapter's for a `… Store` "
                    + ". Features, views and adapters work through the "
                    + "product's `@Interface` contracts; the composition (`… App`, `… Server`) plugs the "
                    + "implementations in. Fix: depend on the contract, and move the code that needs the "
                    + "implementation into its target."
            )
        }
    }
}
