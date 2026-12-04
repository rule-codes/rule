public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// R2, L6: a product's core target (`<Product>`, `… Words`, `… View`, `… SQL`, `… Schema`, `… API`, `… Remote`)
    /// imports rule.codes packages only: no Foundation, `Darwin`, `Glibc`, system framework, file system, threads or
    /// processes, driver, server, UI framework or dependencies library. Foundation enters through an implementation or
    /// a `… Foundation Integration` product. A use case target is core too, and is not judged until its name tells it
    /// apart.
    public static let `core import` = Lint.Rule(
        id: "core import",
        default: .warning,
        controls: [
            .init(
                id: "core import foundation in words",
                source: "import Foundation\npublic enum Words {}",
                path: "Sources/Census Words/Words.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "core import dependencies in the api",
                source: "import HTTP_Router\nimport Dependencies",
                path: "Sources/Census API/API.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "core import rule codes packages",
                source: "public import SQL\nimport Interface\nimport HTML",
                path: "Sources/Census SQL/Rows.swift",
                expectation: .clean
            ),
            .init(
                id: "core import foundation in an implementation",
                source: "import Foundation",
                path: "Sources/Census Mail/Mail.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "core import a test target",
                source: "import Foundation",
                path: "Tests/Census Words Tests/Words Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Rule.productObservation(source, severity: severity, identifier: "core import") { place in
                guard place.core else { return nil }
                return source.tree.statements.flatMap { productImports($0.item) }.compactMap { node in
                    let module = node.path.map(\.name.text).joined(separator: ".")
                    guard let kind = productCoreForbidden(module) else { return nil }
                    return (
                        node.positionAfterSkippingLeadingTrivia,
                        "[core import] [R2]: a core target imports rule.codes packages only. `\(place.target)` "
                            + "imports `\(module)`, \(kind); move the code that needs it into an implementation "
                            + "target (`Store`, an adapter, `Site`), and reach Foundation through a `… Foundation "
                            + "Integration` product."
                    )
                }
            }
        }
    )
}

/// What `module` is when a core target may not import it, or `nil` when it may.
internal func productCoreForbidden(_ dotted: Swift::String) -> Swift::String? {
    let module = Swift::String(dotted.split(separator: ".").first ?? "")
    if module.hasPrefix("Foundation") || module == "CoreFoundation" { return "Foundation" }
    if ["Darwin", "Glibc", "Musl", "WinSDK", "Android", "ucrt", "CRT", "WASILibc"].contains(module) {
        return "the C library"
    }
    if ["Dispatch", "os", "OSLog", "Combine"].contains(module) || productPlatformModules.contains(module) {
        return "a system framework"
    }
    if module.hasPrefix("File_System") || module.hasPrefix("Thread") || module.hasPrefix("Kernel")
        || module.hasPrefix("Process")
    {
        return "a file system, thread or process package"
    }
    if ["SQLite", "PostgreSQL", "GRDB", "PostgresNIO", "MySQLNIO"].contains(module) { return "a database driver" }
    if module.hasPrefix("NIO") || module.hasPrefix("Hummingbird") || module.hasPrefix("HTTP_Server")
        || module == "AsyncHTTPClient" || module == "Vapor"
    {
        return "a server"
    }
    if module == "Dependencies" || module == "DependenciesMacros" || module == "ComposableArchitecture" {
        return "a dependencies library"
    }
    return nil
}

/// Apple's frameworks that only some platforms have.
internal let productPlatformModules: Swift::Set<Swift::String> = [
    "AppKit", "UIKit", "SwiftUI", "Cocoa", "WatchKit", "AVFoundation", "AVFAudio", "AVKit", "ScreenCaptureKit",
    "WebKit", "CloudKit", "Metal", "MetalKit", "Vision", "VisionKit", "Speech", "PhotosUI", "Photos", "PDFKit",
    "QuickLook", "StoreKit", "MapKit", "CoreLocation", "CoreMedia", "CoreVideo", "CoreImage", "CoreText", "QuartzCore",
    "Quartz", "ImageIO", "CoreGraphics", "Security", "CryptoKit", "Network", "UniformTypeIdentifiers", "Accelerate",
    "SystemConfiguration", "CoreServices", "UserNotifications", "AppIntents", "WidgetKit", "CoreData", "SwiftData",
    "CoreSpotlight", "CoreML", "NaturalLanguage", "FoundationModels", "Contacts", "EventKit",
]

/// The `import` declarations of `item`, also inside `#if` clauses.
internal func productImports(_ item: CodeBlockItemSyntax.Item) -> [ImportDeclSyntax] {
    if let node = item.as(ImportDeclSyntax.self) { return [node] }
    guard let conditional = item.as(IfConfigDeclSyntax.self) else { return [] }
    var imports: [ImportDeclSyntax] = []
    for clause in conditional.clauses {
        guard case .statements(let list)? = clause.elements else { continue }
        for statement in list { imports += productImports(statement.item) }
    }
    return imports
}
