internal import File_System
public import Lint
internal import Lint_Rule_Scope
internal import Rule_Linter_Rule_Adapter
internal import Rule_Linter_Rule_Manifest
internal import Rule_Linter_Rule_Seam
internal import SwiftSyntax

extension Lint.Rule {
    internal static func productObservation(
        _ source: borrowing Lint.Source.Parsed,
        severity: Diagnostic.Severity,
        identifier: Swift::String,
        findings: (ProductPlace) -> [(position: AbsolutePosition, message: Swift::String)]?
    ) -> Lint.Rule.Observation {
        guard !Lint.Rule.Scope.File.isManifest(source.path), let place = ProductPlace(source), let found = findings(place)
        else {
            return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
        }
        return Lint.Rule.Observation(
            findings: found.map { finding in
                let location = source.converter.location(for: finding.position)
                return Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: identifier,
                    message: finding.message
                )
            },
            coverage: .measured
        )
    }
}

extension Lint.Rule {
    public static let `ambient input` = Lint.Rule(
        id: "ambient input",
        default: .warning,
        controls: [
            .init(
                id: "ambient input date and uuid",
                source: "func session() -> Session { Session(id: UUID(), opened: Date()) }",
                path: "Sources/Census Store/Store+session.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "ambient input random without generator",
                source: "let token = UInt64.random(in: 0...UInt64.max)\nlet now = Date.now",
                path: "Sources/Census/Token.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "ambient input other draws",
                source: "let coin = Bool.random()\nlet pick = options.randomElement()\nlet order = options.shuffled()\n"
                    + "let id = UUID.init()\nlet later = Date(timeIntervalSinceNow: 60)",
                path: "Sources/Census/Draw.swift",
                expectation: .findings(5)
            ),
            .init(
                id: "ambient input clock read",
                source: "let start = ContinuousClock.now\nlet wake = SuspendingClock.Instant.now",
                path: "Sources/Census Store/Store+timing.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "ambient input taken as parameters",
                source: "func session(id: UUID, at date: Date, using generator: inout some RandomNumberGenerator) "
                    + "-> Session {\n    Session(id: id, opened: date, salt: .random(in: 0...9, using: &generator))\n}",
                path: "Sources/Census Store/Store+session.swift",
                expectation: .clean
            ),
            .init(
                id: "ambient input in a leaf",
                source: "let now = Date()",
                path: "census-server/Sources/Census Server/Server.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            if let test = Lint.Rule.ambientInputs(ofTest: source) { return test }
            return Lint.Rule.productObservation(source, severity: severity, identifier: "ambient input") { place in
                guard place.shippedRoot else { return nil }
                return ProductAmbientInputVisitor.found(in: source.tree).map { found in
                    (
                        found.position,
                        "[ambient input] [E1]: time, identifiers and randomness are inputs to everything in a root. "
                            + "`\(found.text)` in `\(place.target)` makes its own; take it as a parameter, or as a "
                            + "closure handed in at composition."
                    )
                }
            }
        }
    )
}

extension Lint.Rule {
    public static let `client contract` = Lint.Rule(
        id: "client contract",
        default: .warning,
        controls: [
            .init(
                id: "client contract principal parameter",
                source: "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                    + "        func answers(maker: Maker.ID) async throws(Failure) -> [Answer]\n    }\n}",
                path: "Sources/Census/Census.Survey.Client.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "client contract closure and untyped throws",
                source: "@Interface\npublic struct SurveyClient: SurveyClient.Interface {\n    public protocol Interface {\n"
                    + "        func export(to file: URL, progress: @Sendable (Double) -> Void) async throws\n    }\n}",
                path: "Sources/Census/Census.SurveyClient.swift",
                expectation: .findings(3)
            ),
            .init(
                id: "client contract values only",
                source: "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                    + "        func answers(question: Question.ID) async throws(Failure) -> [Answer]\n    }\n}",
                path: "Sources/Census/Census.Survey.Client.swift",
                expectation: .clean
            ),
            .init(
                id: "client contract user that is not the asker",
                source: "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                    + "        func repositories(user: GitHub.Login) async throws(Failure) -> [Repository]\n    }\n}",
                path: "Sources/Census/Census.Client.swift",
                expectation: .clean
            ),
            .init(
                id: "client contract internal store contract",
                source: "@Interface\npublic struct Store: Store.Interface {\n    public protocol Interface {\n"
                    + "        func answers(maker: Maker.ID) async throws -> [Answer]\n    }\n}",
                path: "Sources/Census/Census.Survey.Store.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            ProductClientContractVisitor.findings(in: source.tree).map { finding in
                let location = source.converter.location(for: finding.position)
                return Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "client contract",
                    message: "[client contract] [C2]: a client contract takes no principal, and everything it takes, "
                        + "gives or throws has a coder. " + finding.message
                )
            }
        }
    )
}

internal let productPrincipalNames: Swift::Set<Swift::String> = ["principal", "maker", "session", "asker"]

internal func productNamesPrincipal(_ type: Swift::String) -> Swift::Bool {
    let components = type.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "_" }).map(Swift::String.init)
    let principals: Swift::Set<Swift::String> = ["Principal", "User", "Maker", "Session"]
    return components.first.map(principals.contains) ?? false
}

internal func productCoderless(_ type: TypeSyntax) -> Swift::String? {
    ProductCoderlessWalker.reason(in: type)
}

extension Lint.Rule {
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
                id: "core import unicode cldr in words",
                source: "import Unicode_CLDR\npublic enum Words {}",
                path: "Sources/Census Words/Words.swift",
                expectation: .clean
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
                    if kind == "Foundation", place.role == "Words" {
                        return (
                            node.positionAfterSkippingLeadingTrivia,
                            "[core import] [R2]: a `Words` target imports no Foundation. `\(place.target)` imports "
                                + "`\(module)`; its texts are `String` values and functions of typed domain values, and "
                                + "amounts, dates and lists are formatted through unicode-cldr."
                        )
                    }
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

internal let productPlatformModules: Swift::Set<Swift::String> = [
    "AppKit", "UIKit", "SwiftUI", "Cocoa", "WatchKit", "AVFoundation", "AVFAudio", "AVKit", "ScreenCaptureKit",
    "WebKit", "CloudKit", "Metal", "MetalKit", "Vision", "VisionKit", "Speech", "PhotosUI", "Photos", "PDFKit",
    "QuickLook", "StoreKit", "MapKit", "CoreLocation", "CoreMedia", "CoreVideo", "CoreImage", "CoreText", "QuartzCore",
    "Quartz", "ImageIO", "CoreGraphics", "Security", "CryptoKit", "Network", "UniformTypeIdentifiers", "Accelerate",
    "SystemConfiguration", "CoreServices", "UserNotifications", "AppIntents", "WidgetKit", "CoreData", "SwiftData",
    "CoreSpotlight", "CoreML", "NaturalLanguage", "FoundationModels", "Contacts", "EventKit",
]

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

extension Lint.Rule {
    public static let `heavy dependency` = Lint.Rule(
        id: "heavy dependency",
        default: .warning,
        controls: [
            .init(
                id: "heavy dependency driver in a root target",
                source: "let package = Package(name: \"census\", targets: ["
                    + ".target(name: \"Census Store\", dependencies: [.product(name: \"SQLite\", package: \"sqlite\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "heavy dependency driver in a root test target",
                source: "let package = Package(name: \"census\", targets: ["
                    + ".target(name: \"Census Store\", dependencies: [.product(name: \"SQL\", package: \"sql\")]), "
                    + ".testTarget(name: \"Census Store Tests\", dependencies: [\"Census Store\", "
                    + ".product(name: \"SQLite\", package: \"sqlite\")])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "heavy dependency hummingbird bridge",
                source: "let package = Package(name: \"census\", targets: ["
                    + ".target(name: \"Census Site\", dependencies: [.product(name: \"HTTP Server Hummingbird\", "
                    + "package: \"http-server\"), .product(name: \"HTTP Server\", package: \"http-server\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "heavy dependency test support in a shipped root target",
                source: "let package = Package(name: \"nl.census\", targets: ["
                    + ".target(name: \"NL Census\", dependencies: [.product(name: \"Census Test Support\", "
                    + "package: \"census\")]), .target(name: \"NL Census Test Support\", dependencies: [\"NL Census\", "
                    + ".product(name: \"Census Test Support\", package: \"census\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "heavy dependency heavy trait of a light package",
                source: "let package = Package(name: \"census\", dependencies: [.package(url: "
                    + "\"https://github.com/rule-codes/http-client\", branch: \"main\", traits: [\"AsyncHTTPClient\"])], "
                    + "targets: [.target(name: \"Census Remote\", dependencies: [.product(name: \"HTTP Client\", "
                    + "package: \"http-client\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "heavy dependency in a leaf",
                source: "let package = Package(name: \"census-server\", dependencies: [.package(name: \"census\", "
                    + "path: \"..\")], targets: [.target(name: \"Census Server\", dependencies: ["
                    + ".product(name: \"HTTP Server Hummingbird\", package: \"http-server\")])])",
                path: "census-server/Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "heavy dependency in a leaf linted on its own",
                source: "let package = Package(name: \"census-server\", dependencies: [.package(name: \"census\", "
                    + "path: \"..\")], targets: [.target(name: \"Census Server\", dependencies: ["
                    + ".product(name: \"PostgreSQL\", package: \"postgresql\")])])",
                path: "Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            let nested = !Manifest.isRoot(source)
            let traits = ProductHeavyTraitVisitor.found(in: source.tree)
            return Lint.Rule.observation(manifest: source, severity: severity, identifier: "heavy dependency") { graph in
                guard !productManifestIsLeaf(nested: nested, graph) else { return nil }
                return productHeavyDependencyFindings(graph) + productHeavyTraitFindings(traits, graph)
            }
        }
    )
}

internal func productHeavyTraitFindings(
    _ traits: [(position: AbsolutePosition, trait: Swift::String, package: Swift::String)],
    _ graph: Manifest.Graph
) -> [(position: AbsolutePosition, message: Swift::String)] {
    let shipped = Swift::Set(
        graph.targets.filter { $0.kind != .test }.flatMap { target in
            target.edges.compactMap { edge -> Swift::String? in
                guard case .product(_, let package) = edge.reference else { return nil }
                return package.lowercased()
            }
        }
    )
    return traits.filter { shipped.contains($0.package) }.map { found in
        (
            found.position,
            "[heavy dependency] [R1]: in a package something else depends on, no trait of a dependency brings in a "
                + "heavy package. The root asks `\(found.package)` for its trait `\(found.trait)`, which every "
                + "consumer then resolves; ask for it in a leaf."
        )
    }
}

internal func productHeavyDependencyFindings(
    _ graph: Manifest.Graph
) -> [(position: AbsolutePosition, message: Swift::String)] {
    let statement =
        "[heavy dependency] [R1]: in a package something else depends on, no target but a test target links a heavy "
        + "package (a database driver, NIO or an HTTP server, a UI architecture library, a system C library), and "
        + "no target but a test target or a Test Support target links a Test Support."
    let reason =
        " SwiftPM resolves the dependencies of every product of a dependency, used or not, so it reaches every "
        + "consumer's `Package.resolved`; a test-only dependency reaches none. Move the code that names it into a leaf."
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []
    let invented =
        " Shipped code that links Test Support ships invented data; take what it needs from the other package's core, "
        + "or move the dependency into a test target."
    for target in graph.targets where target.kind != .test {
        if !productIsTestSupport(target.name) {
            for edge in target.edges {
                let support: Swift::String? =
                    switch edge.reference {
                    case .target(let name): productIsTestSupport(name) ? "`\(name)`" : nil
                    case .product(let name, let package): productIsTestSupport(name) ? "`\(name)` of `\(package)`" : nil
                    }
                guard let support else { continue }
                findings.append((edge.position, statement + " `\(target.name)` links \(support)." + invented))
            }
        }
        if target.c, target.kind == .other {
            findings.append((target.position, statement + " `\(target.name)` is a system library." + reason))
        }
        for edge in target.edges {
            guard case .product(let name, let package) = edge.reference, productIsHeavy(name, of: package) else {
                continue
            }
            findings.append(
                (edge.position, statement + " `\(target.name)` links `\(name)` of `\(package)`." + reason)
            )
        }
    }
    return findings
}

extension Lint.Rule {
    public static let `product isolation` = Lint.Rule(
        id: "product isolation",
        default: .warning,
        controls: [
            .init(
                id: "product isolation on a root target",
                source: "let package = Package(name: \"census\", targets: [.target(name: \"Census Feature\", "
                    + "swiftSettings: [.defaultIsolation(MainActor.self)])], swiftLanguageModes: [.v6])\n"
                    + "for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {\n"
                    + "    target.swiftSettings = (target.swiftSettings ?? []) + [\n"
                    + "        .enableUpcomingFeature(\"NonisolatedNonsendingByDefault\"),\n"
                    + "        .enableUpcomingFeature(\"InferIsolatedConformances\"),\n    ]\n}\n",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "product isolation missing features and mode",
                source: "let package = Package(name: \"census\", targets: [.target(name: \"Census\")])",
                path: "Package.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "product isolation on the swiftui target",
                source: "let package = Package(name: \"census-app\", targets: [.target(name: \"Census SwiftUI\", "
                    + "swiftSettings: [.defaultIsolation(MainActor.self)]), .target(name: \"Census App\")], "
                    + "swiftLanguageModes: [.v6])\n"
                    + "for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {\n"
                    + "    target.swiftSettings = (target.swiftSettings ?? []) + [\n"
                    + "        .enableUpcomingFeature(\"NonisolatedNonsendingByDefault\"),\n"
                    + "        .enableUpcomingFeature(\"InferIsolatedConformances\"),\n    ]\n}\n",
                path: "census-app/Package.swift",
                expectation: .clean
            ),
            .init(
                id: "product isolation on an app-named root target",
                source: "let package = Package(name: \"census\", targets: [.target(name: \"Census App\", "
                    + "swiftSettings: [.defaultIsolation(MainActor.self)])], swiftLanguageModes: [.v6])\n"
                    + "for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {\n"
                    + "    target.swiftSettings = (target.swiftSettings ?? []) + [\n"
                    + "        .enableUpcomingFeature(\"NonisolatedNonsendingByDefault\"),\n"
                    + "        .enableUpcomingFeature(\"InferIsolatedConformances\"),\n    ]\n}\n",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "product isolation outside manifest",
                source: "let setting = SwiftSetting.defaultIsolation(MainActor.self)",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            let settings = Product.Settings.Visitor(in: source.tree)
            let nested = !Manifest.isRoot(source)
            return Lint.Rule.observation(manifest: source, severity: severity, identifier: "product isolation") {
                productIsolationFindings($0, settings: settings, leaf: productManifestIsLeaf(nested: nested, $0))
            }
        }
    )
}

internal func productIsolationFindings(
    _ graph: Manifest.Graph,
    settings: Product.Settings.Visitor,
    leaf: Swift::Bool
) -> [(position: AbsolutePosition, message: Swift::String)] {
    let statement =
        "[product isolation] [IS1]: every target of a product is Swift 6 mode with `NonisolatedNonsendingByDefault` "
        + "and `InferIsolatedConformances`, and `.defaultIsolation(MainActor.self)` sits only on an app leaf's UI "
        + "targets (`SwiftUI`, `App`, `Intents`) and their tests."
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []
    if !settings.languageModeSix, let position = graph.position {
        findings.append((position, statement + " The package does not state `swiftLanguageModes: [.v6]`."))
    }
    for target in graph.targets where target.kind != .macro && target.kind != .other {
        let own = settings.targets[target.name] ?? Product.Settings()
        let interface = leaf && productIsInterfaceTarget(target.name)
        if own.mainActor || settings.global.mainActor, !interface {
            findings.append(
                (
                    target.position,
                    statement + " `\(target.name)` is not an app leaf's UI target and is under default MainActor "
                        + "isolation, which pins every client of it to the main actor."
                )
            )
        }
        let features = own.features.union(settings.global.features)
        let missing = ["NonisolatedNonsendingByDefault", "InferIsolatedConformances"].filter { !features.contains($0) }
        if !missing.isEmpty {
            findings.append(
                (
                    target.position,
                    statement + " `\(target.name)` does not enable " + missing.map { "`\($0)`" }.joined(separator: " or ")
                        + "."
                )
            )
        }
    }
    return findings
}

internal func productIsInterfaceTarget(_ name: Swift::String) -> Swift::Bool {
    var words = name.split(separator: " ").map(Swift::String.init)
    if words.last == "Tests" { words.removeLast() }
    return words.last.map(ProductPlace.interfaceRoles.contains) ?? false
}

extension Lint.Rule {
    public static let `layer import` = Lint.Rule(
        id: "layer import",
        default: .warning,
        controls: [
            .init(
                id: "layer import root test on a swiftui adapter",
                source: "let package = Package(name: \"census\", targets: [.target(name: \"Census\"), "
                    + ".testTarget(name: \"Census Tests\", dependencies: [\"Census\", "
                    + ".product(name: \"Feature SwiftUI\", package: \"feature\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "layer import root test on the core",
                source: "let package = Package(name: \"census\", targets: [.target(name: \"Census\"), "
                    + ".testTarget(name: \"Census Tests\", dependencies: [\"Census\", "
                    + ".product(name: \"Feature Test Support\", package: \"feature\")])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "layer import leaf test",
                source: "let package = Package(name: \"census-app\", dependencies: [.package(name: \"census\", "
                    + "path: \"..\")], targets: [.testTarget(name: \"Census SwiftUI Tests\", dependencies: ["
                    + "\"Census SwiftUI\"]), .target(name: \"Census SwiftUI\")])",
                path: "census-app/Package.swift",
                expectation: .clean
            ),
            .init(
                id: "the database and an adapter in a Feature target",
                source: "import Lookout_SQLite\nimport SQLite\nimport GRDB\nimport Lookout_Schema\nimport Spindles_AppKit",
                path: "Sources/Lookout Feature/Settings.swift",
                expectation: .findings(5)
            ),
            .init(
                id: "the database in a SwiftUI target",
                source: "import Almanac_SQL",
                path: "Sources/Almanac SwiftUI/Inbox.View.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "interfaces, the bridge and the Composable Architecture in a Feature target",
                source: "import Lookout_Dependency\nimport Interface_ComposableArchitecture\nimport ComposableArchitecture\nimport Spindles",
                path: "Sources/Lookout Feature/Settings.swift",
                expectation: .clean
            ),
            .init(
                id: "the database in its composition",
                source: "import Lookout_SQLite\nimport SQLite",
                path: "Sources/Lookout/Storage.swift",
                expectation: .clean
            ),
            .init(
                id: "the store in a Feature target",
                source: "import Acme_Books_Store",
                path: "Sources/Acme Books Feature/Desk.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "the store in an adapter",
                source: "import Almanac_Store\nimport WebKit",
                path: "Sources/Almanac WebKit/Lector.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "a manifest's feature, view and adapter that depend on the store",
                source: #"""
                    let package = Package(name: "acme.books", targets: [
                        .target(name: "Acme Books Feature", dependencies: [.target(name: "Acme Books"), .target(name: "Acme Books Store")]),
                        .target(name: "Acme Books Mail", dependencies: ["Acme Books Store", "Acme Books"]),
                        .target(name: "Acme Books Store", dependencies: [.target(name: "Acme Books SQL"), .target(name: "Acme Books Feature")]),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .findings(3)
            ),
            .init(
                id: "a manifest whose layers hold",
                source: #"""
                    let package = Package(name: "acme-books-app", targets: [
                        .target(name: "Acme Books SwiftUI", dependencies: [.product(name: "Acme Books Feature", package: "acme.books")]),
                        .target(name: "Acme Books App", dependencies: [.product(name: "Acme Books Store", package: "acme.books")]),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            guard Lint.Seam.Manifest.prefix(of: source.path.underlying) != nil else {
                return Lint.Framework.layers(source, severity)
            }
            let layers = Lint.Seam.Manifest.observation(
                of: source,
                severity: severity,
                identifier: "layer import",
                findings: Lint.Seam.Manifest.layers
            )
            let nested = !Manifest.isRoot(source)
            let tests = Lint.Rule.observation(manifest: source, severity: severity, identifier: "layer import") { graph in
                guard !productManifestIsLeaf(nested: nested, graph) else { return nil }
                return graph.targets.filter { $0.kind == .test }.flatMap { target in
                    target.edges.compactMap { edge -> (position: AbsolutePosition, message: Swift::String)? in
                        let name: Swift::String
                        switch edge.reference {
                        case .target(let target): name = target
                        case .product(let product, _): name = product
                        }
                        guard let last = name.split(separator: " ").last.map(Swift::String.init),
                            productLeafAdapters.contains(last)
                        else { return nil }
                        return (
                            edge.position,
                            "[layer import] [L7]: a test target in a product's root depends on no adapter that only a "
                                + "leaf may hold (WebKit, CloudKit, AppKit, UIKit, SwiftUI). `\(target.name)` depends "
                                + "on `\(name)`; test it in the leaf that holds it."
                        )
                    }
                }
            }
            return productMerged(layers, tests)
        }
    )
}

internal func productMerged(_ first: Lint.Rule.Observation, _ second: Lint.Rule.Observation) -> Lint.Rule.Observation {
    let coverage: Lint.Rule.Coverage = first.coverage == .measured ? second.coverage : first.coverage
    let applicable = first.applicability == .applicable || second.applicability == .applicable
    return Lint.Rule.Observation(
        findings: first.findings + second.findings,
        coverage: coverage,
        applicability: applicable ? .applicable : .inapplicable
    )
}

internal let productLeafAdapters: Swift::Set<Swift::String> = ["WebKit", "CloudKit", "AppKit", "UIKit", "SwiftUI"]

extension Lint.Rule {
    public static let `main actor in root` = Lint.Rule(
        id: "main actor in root",
        default: .warning,
        controls: [
            .init(
                id: "main actor in root feature",
                source: "@MainActor\npublic struct Survey {}\nextension Survey: @MainActor Equatable {}",
                path: "Sources/Census Feature/Survey.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "main actor in root closure",
                source: "let run = { @MainActor in }",
                path: "Sources/Census Store/Store.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "main actor in root nonisolated",
                source: "public struct Survey {}\nfunc show() async { await MainActor.run { } }",
                path: "Sources/Census Feature/Survey.swift",
                expectation: .clean
            ),
            .init(
                id: "main actor in root target named for an app",
                source: "@MainActor\nstruct SurveyView {}",
                path: "Sources/Census App/SurveyView.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "main actor in root app leaf",
                source: "@MainActor\nstruct SurveyView {}",
                path: "census-app/Sources/Census SwiftUI/SurveyView.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Rule.productObservation(source, severity: severity, identifier: "main actor in root") { place in
                guard place.shippedRoot else { return nil }
                var found: [(position: AbsolutePosition, message: Swift::String)] = []
                for token in source.tree.tokens(viewMode: .sourceAccurate) where token.text == "MainActor" {
                    guard token.previousToken(viewMode: .sourceAccurate)?.tokenKind == .atSign else { continue }
                    found.append(
                        (
                            token.positionAfterSkippingLeadingTrivia,
                            "[main actor in root] [IS2]: a product's root is nonisolated; the shell chooses the "
                                + "isolation (`Store` on the main actor, `StoreActor` for tests and background work). "
                                + "`\(place.target)` writes `@MainActor`; remove it, and let an app leaf's target "
                                + "take the main actor."
                        )
                    )
                }
                return found
            }
        }
    )
}

extension Lint.Rule {
    public static let `markup as text` = Lint.Rule(
        id: "markup as text",
        default: .warning,
        controls: [
            .init(
                id: "markup as text raw html",
                source: "let footer = HTML.Raw(\"<footer class=\\\"site\\\">census</footer>\")",
                path: "Sources/Census HTML/Footer.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "markup as text css literal",
                source: "let style = \"\"\"\n    .survey h1 { font-weight: 600; }\n    @media (max-width: 600px) {}\n    \"\"\"",
                path: "Sources/Census HTML/Style.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "markup as text css joined from literals",
                source: "let sheet = \"body{margin:0}\"\n    + \"@media(prefers-color-scheme:dark){body{color:#fff}}\"\n"
                    + "    + \"nav{margin-bottom:1rem}\"",
                path: "Sources/Census HTML/Style.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "markup as text placeholders in help",
                source: "let usage = \"Usage: census-server fetch <commit> <path> [--into <text>]\"",
                path: "Sources/Census Server/Fetch.swift",
                expectation: .clean
            ),
            .init(
                id: "markup as text class attribute",
                source: "let card = div { title }.attribute(\"class\", \"card\")",
                path: "Sources/Census HTML/Card.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "markup as text dsl and plain text",
                source: "let card = div { h1 { words.title } }.css.fontWeight(.semibold)\n"
                    + "let note = \"Array<Int> is a type; a < b, and {\\\"json\\\": 1}\"",
                path: "Sources/Census HTML/Card.swift",
                expectation: .clean
            ),
            .init(
                id: "markup as text in tests",
                source: "let expected = \"<p>census</p>\"",
                path: "Tests/Census HTML Tests/Footer Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Rule.productObservation(source, severity: severity, identifier: "markup as text") { place in
                guard !place.test else { return nil }
                return ProductMarkupVisitor.found(in: source.tree).map { found in
                    (
                        found.position,
                        "[markup as text]: a product writes its pages, styles and drawings with the DSLs (html, css, "
                            + "svg), never as text. `\(place.target)` writes \(found.text); build it with the DSL."
                    )
                }
            }
        }
    )
}

extension Lint.Rule {
    public static let `notification center` = Lint.Rule(
        id: "notification center",
        default: .warning,
        controls: [
            .init(
                id: "notification center own event",
                source: "extension Notification.Name {\n    static let surveyChanged = Notification.Name(\"surveyChanged\")\n}\n"
                    + "func changed() { NotificationCenter.default.post(name: .surveyChanged, object: nil) }",
                path: "Sources/Census Store/Store+changed.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "notification center name as self and a center in a variable",
                source: "extension Notification.Name {\n    static let surveyChanged = Self(\"surveyChanged\")\n}\n"
                    + "func changed(center: NotificationCenter) { center.post(name: .surveyChanged, object: nil) }",
                path: "Sources/Census Store/Store+changed.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "notification center observing its own event",
                source: "let changes = NotificationCenter.default.notifications(named: .surveyChanged)",
                path: "Sources/Census Feature/Survey.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "notification center system notification",
                source: "let wakes = NotificationCenter.default.notifications(named: NSWorkspace.didWakeNotification)\n"
                    + "let keyboard = NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)",
                path: "Sources/Census Power/Power.swift",
                expectation: .clean
            ),
            .init(
                id: "notification center system notification outside an adapter",
                source: "let wakes = NotificationCenter.default.notifications(named: NSWorkspace.didWakeNotification)",
                path: "Sources/Census Feature/Survey.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "notification center in tests",
                source: "NotificationCenter.default.post(name: .surveyChanged, object: nil)",
                path: "Tests/Census Tests/Survey Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Rule.productObservation(source, severity: severity, identifier: "notification center") { place in
                guard !place.test else { return nil }
                return ProductNotificationVisitor.found(in: source.tree, adapter: place.adapter).map { found in
                    (
                        found.position,
                        "[notification center] [IS8]: a product's own events are contracts, never "
                            + "`NotificationCenter`: a followed read (`Observing`) for what changes, the navigation "
                            + "`@Interface` for a route, `feature`'s events between features. `\(place.target)` "
                            + "uses \(found.text); only an adapter target that wraps a system notification observes one."
                    )
                }
            }
        }
    )
}

extension Lint.Rule {
    public static let `word outside words` = Lint.Rule(
        id: "word outside words",
        default: .warning,
        controls: [
            .init(
                id: "word outside words text literal",
                source: "import SwiftUI\nstruct Row: View {\n    var body: some View { Text(\"No answers yet\") }\n}",
                path: "Sources/Census SwiftUI/Row.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "word outside words label literal",
                source: "import SwiftUI\nlet label = Label(\"Archive\", systemImage: \"archivebox\")",
                path: "Sources/Census SwiftUI/Toolbar.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "word outside words button and title",
                source: "import SwiftUI\nlet list = List {}.navigationTitle(\"Answers\")\n"
                    + "let archive = Button(\"Archive\") {}",
                path: "Sources/Census SwiftUI/List.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "word outside words qualified text literal",
                source: "import SwiftUI\nlet empty = SwiftUI.Text(\"No answers yet\")",
                path: "Sources/Census SwiftUI/Row.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "word outside words from words",
                source: "import SwiftUI\nstruct Row: View {\n    let words: Words\n"
                    + "    var body: some View { Text(words.empty); Text(\"\\(count) / \\(total)\"); Text(verbatim: \"x\") }\n}",
                path: "Sources/Census SwiftUI/Row.swift",
                expectation: .clean
            ),
            .init(
                id: "word outside words in words",
                source: "import SwiftUI\nlet title = Text(\"No answers yet\")",
                path: "Sources/Census Words/Words.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            let swiftUI = source.tree.statements.flatMap { productImports($0.item) }.contains { node in
                node.path.first?.name.text == "SwiftUI"
            }
            return Lint.Rule.productObservation(source, severity: severity, identifier: "word outside words") { place in
                guard !place.test, place.role != "Words", !place.target.hasSuffix("Test Support"), swiftUI else {
                    return nil
                }
                return ProductWordVisitor.literals(in: source.tree).map { literal in
                    (
                        literal.position,
                        "[word outside words] [V1]: every word a product's own code shows lives in `<Product> "
                            + "Words`. `\(literal.callee)(\"\(literal.text)\")` in `\(place.target)` shows words of "
                            + "its own; take them from `<Product> Words`."
                    )
                }
            }
        }
    )
}

extension Lint.Rule {
    public static let `capital type name` = Lint.Rule(
        id: "capital type name",
        default: .warning,
        controls: [
            .init(
                id: "capital type name top-level",
                source: "enum API {}\nstruct HTML {}\nprotocol MCP {}",
                path: "Sources/Census/API.swift",
                expectation: .findings(3)
            ),
            .init(
                id: "capital type name nested and aliased",
                source: "enum Census { enum API {} }\ntypealias URL = Census.Address\nstruct Page {}",
                path: "Sources/Census/Census.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard let place = ProductPlace(source), !place.test else { return [] }
            return source.tree.statements.compactMap { item -> Diagnostic.Record? in
                guard let declaration = item.item.as(DeclSyntax.self), !declaration.is(TypeAliasDeclSyntax.self),
                    declaration.is(StructDeclSyntax.self) || declaration.is(ClassDeclSyntax.self)
                        || declaration.is(EnumDeclSyntax.self) || declaration.is(ActorDeclSyntax.self)
                        || declaration.is(ProtocolDeclSyntax.self),
                    let name = declaration.asProtocol((any NamedDeclSyntax).self)?.name.text,
                    name.count(where: \.isUppercase) >= 2, !name.contains(where: \.isLowercase)
                else { return nil }
                return Lint.Scope.record(
                    at: declaration,
                    in: source,
                    severity: severity,
                    identifier: "capital type name",
                    message: "[capital type name]: a top-level type is named as a word, never in capitals. Rename "
                        + "`\(name)`, or nest it in the type named for the product; a `typealias` may keep the "
                        + "capitals."
                )
            }
        }
    )
}

extension Lint.Rule {
    public static let `preconcurrency import` = Lint.Rule(
        id: "preconcurrency import",
        default: .warning,
        controls: [
            .init(
                id: "preconcurrency import in a product",
                source: "@preconcurrency import AVFoundation\nimport Census",
                path: "Sources/Census Camera/Camera.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "preconcurrency import plain imports",
                source: "import AVFoundation\nimport Census",
                path: "Sources/Census Camera/Camera.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            source.tree.statements.compactMap { item -> Diagnostic.Record? in
                guard let declaration = item.item.as(ImportDeclSyntax.self),
                    let attribute = declaration.attributes.first(where: {
                        $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "preconcurrency"
                    })
                else { return nil }
                return Lint.Scope.record(
                    at: attribute,
                    in: source,
                    severity: severity,
                    identifier: "preconcurrency import",
                    message: "[preconcurrency import]: a product imports every module as it is, never with "
                        + "`@preconcurrency`. `\(declaration.path.trimmedDescription)` is imported so; isolate what "
                        + "is not `Sendable` in the adapter named for the framework, and state its isolation."
                )
            }
        }
    )
}

extension Lint.Rule {
    public static let `executable declaration` = Lint.Rule(
        id: "executable declaration",
        default: .warning,
        controls: [
            .init(
                id: "executable declaration beside the entry point",
                source: "import Census\n@main struct Main { static func main() async { await serve(Census.routes) } }\n"
                    + "struct Routes {}\nfunc serve(_ routes: Routes) async {}\nextension Census.Page { var path: String { \"\" } }",
                path: "Hosts/census/Main.swift",
                expectation: .findings(3)
            ),
            .init(
                id: "executable declaration the entry point alone",
                source: "import Census\nlet server = Census.Server()\nawait server.run()",
                path: "Hosts/census/main.swift",
                expectation: .clean
            ),
            .init(
                id: "executable declaration an app with its scene body",
                source: "import SwiftUI\n@main struct App: SwiftUI.App { var body: some Scene { WindowGroup { Text(\"\") } } }",
                path: "Hosts/Guestbook/App.swift",
                expectation: .clean
            ),
            .init(
                id: "executable declaration a library target",
                source: "struct Routes {}",
                path: "Sources/Census/Routes.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard let target = executableTarget(source) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let found = source.tree.statements.compactMap { item -> (position: AbsolutePosition, name: Swift::String)? in
                guard let declaration = item.item.as(DeclSyntax.self) else { return nil }
                if declaration.is(ImportDeclSyntax.self) || declaration.is(VariableDeclSyntax.self)
                    || declaration.is(IfConfigDeclSyntax.self)
                {
                    return nil
                }
                if let attributes = declaration.asProtocol((any WithAttributesSyntax).self)?.attributes,
                    attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "main" })
                {
                    return nil
                }
                let name =
                    declaration.asProtocol((any NamedDeclSyntax).self)?.name.text
                    ?? declaration.as(ExtensionDeclSyntax.self).map { "extension " + $0.extendedType.trimmedDescription }
                    ?? "\(declaration.kind)"
                return (declaration.positionAfterSkippingLeadingTrivia, name)
            }
            return Lint.Rule.Observation(
                findings: found.map { found in
                    Lint.Scope.record(
                        at: found.position,
                        in: source,
                        severity: severity,
                        identifier: "executable declaration",
                        message: "[executable declaration] [R8]: an executable target holds only its entry point, the "
                            + "`@main` type or the top-level code of `main.swift`. `\(found.name)` in `\(target)` "
                            + "belongs in a library target, where tests reach it."
                    )
                },
                coverage: .measured
            )
        }
    )
}

private func executableTarget(_ source: borrowing Lint.Source.Parsed) -> Swift::String? {
    let components = ManifestPackageSources.relative(source).split(separator: "/").map(Swift::String.init)
    if components.dropLast().contains("Hosts") { return "Hosts" }
    guard let anchor = components.dropLast().firstIndex(of: "Sources"), anchor + 2 < components.count,
        let root = Lint.Rule.Scope.File.root(of: source)
    else { return nil }
    let folder = ([root] + components[..<anchor]).joined(separator: "/")
    let target = components[anchor + 1]
    guard ManifestPackageSources.graph(root: folder)?.target(named: target)?.kind == .executable else { return nil }
    return target
}

extension Lint.Rule {
    public static let `nested package` = Lint.Rule(
        id: "nested package",
        default: .warning,
        controls: [
            .init(
                id: "nested package with no heavy package",
                source: "let package = Package(name: \"census-app\", dependencies: [.package(name: \"census\", "
                    + "path: \"..\")], targets: [.target(name: \"Census App\", dependencies: ["
                    + ".product(name: \"Census\", package: \"census\")])])",
                path: "census-app/Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "nested package named for another repository",
                source: "let package = Package(name: \"law-server\", dependencies: [.package(name: \"census\", "
                    + "path: \"..\"), .package(url: \"https://github.com/rule-codes/postgresql\", branch: \"main\")], "
                    + "targets: [.target(name: \"Census Server\", dependencies: ["
                    + ".product(name: \"PostgreSQL\", package: \"postgresql\")])])",
                path: "law-server/Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "nested package server leaf",
                source: "let package = Package(name: \"census-server\", dependencies: [.package(name: \"census\", "
                    + "path: \"..\"), .package(url: \"https://github.com/rule-codes/postgresql\", branch: \"main\")], "
                    + "targets: [.target(name: \"Census Server\", dependencies: ["
                    + ".product(name: \"PostgreSQL\", package: \"postgresql\")])])",
                path: "census-server/Package.swift",
                expectation: .clean
            ),
            .init(
                id: "nested package linted on its own",
                source: "let package = Package(name: \"wrong-name\", dependencies: [.package(name: \"census\", "
                    + "path: \"..\")], targets: [.target(name: \"Census App\", dependencies: ["
                    + ".product(name: \"Census\", package: \"census\")])])",
                path: "Package.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "nested package root manifest",
                source: "let package = Package(name: \"census\", targets: [.target(name: \"Census\")])",
                path: "Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            let relative = ManifestPackageSources.relative(source).split(separator: "/").map(Swift::String.init)
            let nested = relative.count >= 2
            let linted = productRepositoryRoot(source)
            let folder =
                nested
                ? relative[relative.count - 2]
                : linted.flatMap { $0.split(separator: "/").last.map(Swift::String.init) }.flatMap { $0 == "." ? nil : $0 }
            let root = nested ? linted : linted.map { $0 + "/.." }
            let leaf = nested ? linted.map { $0 + "/" + relative.dropLast().joined(separator: "/") } : linted
            return Lint.Rule.observation(manifest: source, severity: severity, identifier: "nested package") { graph in
                guard productManifestIsLeaf(nested: nested, graph) else { return nil }
                return productNestedPackageFindings(graph, folder: folder)
                    + productNestedPackageDependentFindings(graph, root: root, leaf: leaf)
            }
        }
    )
}

internal func productNestedPackageFindings(
    _ graph: Manifest.Graph,
    folder: Swift::String?
) -> [(position: AbsolutePosition, message: Swift::String)] {
    let statement =
        "[nested package] [R3]: a package nested in a product's repository is a leaf: it exists only for a heavy set, "
        + "and its folder and package are named for the repository plus `-app`, `-server`, `-film` or `-cli`."
    guard let position = graph.position else { return [] }
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []
    let heavy =
        graph.dependencies.contains { productHeavyPackages.contains($0.identity) }
        || graph.targets.contains { target in
            target.c && target.kind == .other
                || target.edges.contains { edge in
                    guard case .product(let name, let package) = edge.reference else { return false }
                    return productIsHeavy(name, of: package)
                }
        }
    if !heavy {
        findings.append(
            (
                position,
                statement + " `\(graph.name ?? folder ?? "")` links no heavy package; fold its targets into the root, "
                    + "or remove the leaf."
            )
        )
    }
    let name = graph.name ?? ""
    let suffix = ["-app", "-server", "-film", "-cli"].first { name.hasSuffix($0) }
    let repository = graph.dependencies.first { $0.path == ".." }?.name
    var wanted: [Swift::String] = []
    if let repository {
        wanted = ["-app", "-server", "-film", "-cli"].map { Swift::String(repository.map { $0 == "." ? "-" : $0 }) + $0 }
    }
    if (folder.map { name != $0 } ?? false) || suffix == nil || (!wanted.isEmpty && !wanted.contains(name)) {
        let expected =
            repository.map { "`\(Swift::String($0.map { $0 == "." ? "-" : $0 }))-app`, `-server`, `-film` or `-cli`" }
            ?? "the repository's name plus `-app`, `-server`, `-film` or `-cli`"
        findings.append(
            (
                position,
                statement + (folder.map { " The folder `\($0)` holds" } ?? " The leaf is") + " the package `\(name)`; "
                    + "name both \(expected)."
            )
        )
    }
    return findings
}

private func productRepositoryRoot(_ source: borrowing Lint.Source.Parsed) -> Swift::String? {
    if let root = Lint.Rule.Scope.File.root(of: source) { return root }
    let file = Swift::String(source.file.name.path.map { $0 == "\\" ? "/" : $0 })
    let relative = ManifestPackageSources.relative(source)
    guard !relative.isEmpty, file == "./" + relative else { return nil }
    return "."
}

internal func productNestedPackageDependentFindings(
    _ graph: Manifest.Graph,
    root: Swift::String?,
    leaf: Swift::String?
) -> [(position: AbsolutePosition, message: Swift::String)] {
    guard let root, let leaf, let repository = graph.dependencies.first(where: { $0.path == ".." })?.name else {
        return []
    }
    return graph.dependencies.compactMap { dependency in
        guard dependency.path == nil else { return nil }
        let checkouts = [leaf + "/.build/checkouts/", root + "/.build/checkouts/", root + "/../"]
        guard let other = checkouts.lazy.compactMap({ ManifestPackageSources.graph(root: $0 + dependency.identity) }).first,
            other.dependencies.contains(where: { $0.identity == repository || $0.name == repository })
        else { return nil }
        return (
            dependency.position,
            "[nested package] [R6]: a leaf names no repository that depends on its root, and so no second product. "
                + "`\(dependency.identity)` depends on `\(repository)`; compose the two in a host repository "
                + "(`<organisation>-host`), which links both roots."
        )
    }
}

extension Lint.Rule {
    public static let `string catalog` = Lint.Rule(
        id: "string catalog",
        default: .warning,
        controls: [
            .init(
                id: "string catalog of the interface",
                source: "let package = Package(name: \"census-app\")",
                path: "Package.swift",
                expectation: .findings(1),
                documents: ["Sources/Census App/Localizable.xcstrings", "Sources/Census App/InfoPlist.xcstrings"]
            ),
            .init(
                id: "string catalog what the system reads",
                source: "let package = Package(name: \"census-app\")",
                path: "Package.swift",
                expectation: .clean,
                documents: ["Sources/Census App/InfoPlist.xcstrings", "Sources/Census App/AppShortcuts.xcstrings"]
            ),
        ],
        observe: { source, severity in
            guard let folder = Lint.Seam.Manifest.prefix(of: source.path.underlying) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let catalogs: [(path: Swift::String, keys: [Swift::String]?)]
            var admitted: Swift::Set<Swift::String> = []
            if let root = Lint.Rule.Scope.File.root(of: source) {
                let files = stringCatalogFiles(under: root, relative: folder + "Sources")
                catalogs = files.filter { $0.hasSuffix(".xcstrings") }.map { path in
                    (path, Lint.Rule.Scope.File.text(at: root + "/" + path).map(stringCatalogKeys) ?? [])
                }
                for path in files where path.hasSuffix(".swift") {
                    guard let text = Lint.Rule.Scope.File.text(at: root + "/" + path), text.contains("import AppIntents") else {
                        continue
                    }
                    admitted.formUnion(stringCatalogLiterals(text))
                }
            } else {
                catalogs = source.index.documents.filter { $0.hasPrefix(folder) && $0.hasSuffix(".xcstrings") }.sorted()
                    .map { ($0, nil) }
            }
            let statement =
                "[string catalog] [V2]: a product's words live in its `Words` target; a String Catalog holds only "
                + "what the system reads from one: `Info.plist` strings, App Shortcuts phrases and App Intents titles."
            var findings: [Diagnostic.Record] = []
            for catalog in catalogs {
                let name = catalog.path.split(separator: "/").last.map(Swift::String.init) ?? catalog.path
                guard name != "InfoPlist.xcstrings", name != "AppShortcuts.xcstrings" else { continue }
                guard let keys = catalog.keys else {
                    findings.append(
                        Manifest.record(
                            source,
                            severity: severity,
                            identifier: "string catalog",
                            message: statement + " `\(catalog.path)` is a catalog of the interface; move its words "
                                + "into the `Words` target."
                        )
                    )
                    continue
                }
                for key in keys where !admitted.contains(key) {
                    findings.append(
                        Manifest.record(
                            source,
                            severity: severity,
                            identifier: "string catalog",
                            message: statement + " `\(key)` in `\(catalog.path)` is no App Intents title; move it "
                                + "into the `Words` target."
                        )
                    )
                }
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

private func stringCatalogFiles(under root: Swift::String, relative: Swift::String) -> [Swift::String] {
    let directory: File.Directory
    do { directory = try File.Directory(validating: root + "/" + relative) } catch { return [] }
    var files: [Swift::String] = []
    for name in Lint.Rule.Scope.File.entries(in: directory) {
        let path = relative + "/" + name
        if Lint.Rule.Scope.File.isDirectory(root + "/" + path) {
            guard !Lint.Rule.Scope.File.skipped.contains(name) else { continue }
            files += stringCatalogFiles(under: root, relative: path)
        } else {
            files.append(path)
        }
    }
    return files
}

private func stringCatalogKeys(_ text: Swift::String) -> [Swift::String] {
    let characters = Swift::Array(text)
    guard let start = text.firstRange(of: "\"strings\"") else { return [] }
    var index = text.distance(from: text.startIndex, to: start.upperBound)
    while index < characters.count, characters[index] != "{" { index += 1 }
    var depth = 0
    var keys: [Swift::String] = []
    var expectingKey = true
    while index < characters.count {
        let character = characters[index]
        if character == "\"" {
            var end = index + 1
            var value = ""
            while end < characters.count, characters[end] != "\"" {
                if characters[end] == "\\", end + 1 < characters.count { end += 1 }
                value.append(characters[end])
                end += 1
            }
            if depth == 1, expectingKey { keys.append(value) }
            index = end
        } else if character == "{" || character == "[" {
            depth += 1
            expectingKey = true
        } else if character == "}" || character == "]" {
            depth -= 1
            if depth == 0 { break }
        } else if character == ":" {
            expectingKey = false
        } else if character == "," {
            expectingKey = true
        }
        index += 1
    }
    return keys
}

private func stringCatalogLiterals(_ text: Swift::String) -> Swift::Set<Swift::String> {
    var literals: Swift::Set<Swift::String> = []
    var current: Swift::String?
    for character in text {
        if character == "\"" {
            if let value = current {
                literals.insert(value)
                current = nil
            } else {
                current = ""
            }
        } else if character == "\n" {
            current = nil
        } else {
            current?.append(character)
        }
    }
    return literals
}

extension Lint.Rule {
    public static let `xcode package reference` = Lint.Rule(
        id: "xcode package reference",
        default: .warning,
        controls: [
            .init(
                id: "xcode package reference another checkout",
                source: "relativePath = \"../../rule-codes/sqlite\";\nrelativePath = ..;",
                path: "census-app/Census.xcodeproj/project.pbxproj",
                expectation: .findings(1)
            ),
            .init(
                id: "xcode package reference the leaf and its root",
                source: "relativePath = .;\nrelativePath = ..;",
                path: "census-app/Census.xcodeproj/project.pbxproj",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            let path = source.path.underlying
            if path.hasSuffix(".pbxproj") {
                return Lint.Rule.Observation(
                    findings: xcodePackageReferences(source.tree.description).map { reference in
                        Manifest.record(
                            source,
                            severity: severity,
                            identifier: "xcode package reference",
                            message: xcodePackageReferenceMessage(reference, project: path)
                        )
                    },
                    coverage: .measured
                )
            }
            guard Manifest.isRoot(path: path), let root = Lint.Rule.Scope.File.root(of: source) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            var findings: [Diagnostic.Record] = []
            for project in xcodeProjects(under: root, relative: "") {
                guard let text = Lint.Rule.Scope.File.text(at: root + "/" + project + "/project.pbxproj") else { continue }
                for reference in xcodePackageReferences(text) {
                    findings.append(
                        Manifest.record(
                            source,
                            severity: severity,
                            identifier: "xcode package reference",
                            message: xcodePackageReferenceMessage(reference, project: project)
                        )
                    )
                }
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

private func xcodePackageReferenceMessage(_ reference: Swift::String, project: Swift::String) -> Swift::String {
    "[xcode package reference]: an Xcode project references only the local packages beside it: `.`, its own leaf, and "
        + "`..`, its root. `\(project)` references `\(reference)`; take it as a dependency of the root's manifest."
}

private func xcodePackageReferences(_ text: Swift::String) -> [Swift::String] {
    text.split(separator: "\n").compactMap { line -> Swift::String? in
        let trimmed = line.drop { $0 == " " || $0 == "\t" }
        guard trimmed.hasPrefix("relativePath = ") else { return nil }
        var value = Swift::String(trimmed.dropFirst("relativePath = ".count))
        if value.hasSuffix(";") { value.removeLast() }
        if value.hasPrefix("\""), value.hasSuffix("\""), value.count >= 2 { value = Swift::String(value.dropFirst().dropLast()) }
        return value == "." || value == ".." || value == "./" || value == "../" ? nil : value
    }
}

private func xcodeProjects(under root: Swift::String, relative: Swift::String) -> [Swift::String] {
    let folder = relative.isEmpty ? root : root + "/" + relative
    let directory: File.Directory
    do { directory = try File.Directory(validating: folder) } catch { return [] }
    var projects: [Swift::String] = []
    for name in Lint.Rule.Scope.File.entries(in: directory) {
        let path = relative.isEmpty ? name : relative + "/" + name
        guard Lint.Rule.Scope.File.isDirectory(root + "/" + path) else { continue }
        if name.hasSuffix(".xcodeproj") {
            projects.append(path)
        } else if !Lint.Rule.Scope.File.skipped.contains(name), !name.hasPrefix("."), name != "Sources", name != "Tests" {
            projects += xcodeProjects(under: root, relative: path)
        }
    }
    return projects
}

extension Lint.Rule {
    public static let `shell store` = Lint.Rule(
        id: "shell store",
        default: .warning,
        controls: [
            .init(
                id: "shell store app leaf",
                source: #"""
                    let package = Package(name: "census-app", dependencies: [.package(name: "census", path: "..")], targets: [
                        .target(name: "Census App", dependencies: [
                            .product(name: "Census Store", package: "census"), .product(name: "Census", package: "census"),
                        ]),
                        .target(name: "Census SwiftUI", dependencies: [.product(name: "Census Store", package: "census")]),
                        .testTarget(name: "Census App Tests", dependencies: [.product(name: "Census Store", package: "census")]),
                    ])
                    """#,
                path: "census-app/Package.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "shell store server leaf and command line leaf",
                source: #"""
                    let package = Package(name: "census-server", dependencies: [.package(name: "census", path: "..")], targets: [
                        .target(name: "Census Server", dependencies: [.product(name: "Census Store", package: "census")]),
                        .executableTarget(name: "census-server", dependencies: [.product(name: "Board Store", package: "board")]),
                    ])
                    """#,
                path: "census-server/Package.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "shell store command and mcp in the root",
                source: #"""
                    let package = Package(name: "census", targets: [
                        .target(name: "Census Command", dependencies: [.target(name: "Census Store")]),
                        .target(name: "Census MCP", dependencies: ["Census Store", "Census"]),
                        .target(name: "Census Store", dependencies: [.target(name: "Census SQL")]),
                        .target(name: "Census Test Support", dependencies: [.target(name: "Census Store")]),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "shell store shells over the contracts",
                source: #"""
                    let package = Package(name: "census-cli", dependencies: [.package(name: "census", path: "..")], targets: [
                        .target(name: "Census CLI", dependencies: [
                            .product(name: "Census", package: "census"), .product(name: "Census Remote", package: "census"),
                            .product(name: "Census Command", package: "census"),
                        ]),
                        .testTarget(name: "Census CLI Tests", dependencies: [.product(name: "Census Store", package: "census")]),
                    ])
                    """#,
                path: "census-cli/Package.swift",
                expectation: .clean
            ),
            .init(
                id: "shell store the server and app leaves open the store over their driver",
                source: #"""
                    let package = Package(name: "census-server", dependencies: [.package(name: "census", path: "..")], targets: [
                        .target(name: "Census Server", dependencies: [
                            .product(name: "Census Store", package: "census"),
                            .product(name: "PostgreSQL", package: "postgresql"),
                        ]),
                        .executableTarget(name: "census-server", dependencies: [.target(name: "Census Server")]),
                    ])
                    """#,
                path: "census-server/Package.swift",
                expectation: .clean
            ),
            .init(
                id: "shell store a command line leaf with a driver",
                source: #"""
                    let package = Package(name: "census-cli", dependencies: [.package(name: "census", path: "..")], targets: [
                        .target(name: "Census CLI", dependencies: [
                            .product(name: "Census Store", package: "census"), .product(name: "SQLite", package: "sqlite"),
                        ]),
                    ])
                    """#,
                path: "census-cli/Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "shell store the film leaf and the root's use case",
                source: #"""
                    let package = Package(name: "census", targets: [
                        .target(name: "Census Survey", dependencies: [.target(name: "Census Store")]),
                        .target(name: "Census Store", dependencies: [.target(name: "Census SQL")]),
                    ])
                    """#,
                path: "Package.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "shell store") { manifest in
                Lint.Rule.shellStoreFindings(manifest)
            }
        }
    )
}

extension Lint.Rule {
    internal static func shellStoreFindings(_ manifest: Lint.Seam.Manifest) -> [Lint.Seam.Manifest.Finding] {
        let leaf = shellLeaf(manifest)
        let composes = shellComposes(manifest)
        var findings: [Lint.Seam.Manifest.Finding] = []
        for target in Lint.Seam.Manifest.targets(of: manifest).sorted() where !shellSpared(target) {
            guard leaf || shellRoles.contains(where: { shell(target, is: $0) }) else { continue }
            if composes, shellOpensDatabase(manifest.dependencies[target] ?? []) { continue }
            for dependency in manifest.dependencies[target] ?? [] where shell(dependency.name, is: "Store") {
                let message: Swift::String =
                    "[shell store]: an app, a command line, an MCP server and the server are shells over the "
                    + "product root: each calls the client contracts or the use cases, and never imports a `Store` "
                    + "target. `\(target)` depends on `\(dependency.name)`; call a client contract or a use case "
                    + "instead, and let the use case hold the store. An app or server leaf that opens the database "
                    + "over its driver may build the store there and hand it on."
                findings.append(.init(node: dependency.node, message: message))
            }
        }
        return findings
    }

    internal static let shellRoles: [Swift::String] = ["App", "Command", "MCP", "Server"]

    internal static let shellLeaves: Swift::Set<Swift::String> = ["app", "server", "cli"]

    internal static func shell(_ target: Swift::String, is role: Swift::String) -> Swift::Bool {
        target == role || target.hasSuffix(" " + role)
    }

    internal static func shellSpared(_ target: Swift::String) -> Swift::Bool {
        shell(target, is: "Test Support") || shell(target, is: "Store")
    }

    internal static func shellLeaf(_ manifest: Lint.Seam.Manifest) -> Swift::Bool {
        shellLeafKind(manifest).map(shellLeaves.contains) ?? false
    }

    internal static let shellComposers: Swift::Set<Swift::String> = ["app", "server"]

    internal static let shellDrivers: Swift::Set<Swift::String> = ["PostgreSQL", "SQLite"]

    internal static func shellComposes(_ manifest: Lint.Seam.Manifest) -> Swift::Bool {
        shellLeafKind(manifest).map(shellComposers.contains) ?? false
    }

    internal static func shellOpensDatabase(_ dependencies: [Lint.Seam.Manifest.Dependency]) -> Swift::Bool {
        dependencies.contains { shellDrivers.contains($0.name) }
    }

    internal static func shellLeafKind(_ manifest: Lint.Seam.Manifest) -> Swift::String? {
        guard Lint.Seam.Role.isLeaf(manifest), let name = manifest.name else { return nil }
        return name.split(whereSeparator: { $0 == "-" || $0 == "." || $0 == "_" }).last.map { $0.lowercased() }
    }
}
