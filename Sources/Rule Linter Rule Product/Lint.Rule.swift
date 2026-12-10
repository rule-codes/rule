public import Lint
internal import Linter_Rule_Scope
internal import Rule_Linter_Rule_Adapter
internal import Rule_Linter_Rule_Manifest
internal import Rule_Linter_Rule_Seam
internal import SwiftSyntax

extension Lint.Rule {
    /// The observation of a product rule over one source file: inapplicable where `findings` gives `nil` (a file in
    /// no target, or a target the rule does not judge).
    internal static func productObservation(
        _ source: borrowing Lint.Source.Parsed,
        severity: Diagnostic.Severity,
        identifier: Swift::String,
        findings: (ProductPlace) -> [(position: AbsolutePosition, message: Swift::String)]?
    ) -> Lint.Rule.Observation {
        guard !Lint.Scope.File.isManifest(source.path), let place = ProductPlace(source), let found = findings(place)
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
    /// E1: time, identifiers and randomness are inputs to everything in a product's root. In a root's targets that
    /// ship (not a leaf's, not tests): no `Date()`, `Date.now`, `UUID()`, `ContinuousClock()`, `SuspendingClock()`,
    /// `ContinuousClock.now`, `SuspendingClock.now`, `Date(timeIntervalSinceNow:)`, `SystemRandomNumberGenerator`, or
    /// `.random(…)`, `.randomElement()`, `.shuffled()` or `.shuffle()` without a generator.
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
            Lint.Rule.productObservation(source, severity: severity, identifier: "ambient input") { place in
                guard place.shippedRoot else { return nil }
                let visitor = ProductAmbientInputVisitor(viewMode: .sourceAccurate)
                visitor.walk(source.tree)
                return visitor.found.map { found in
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
    /// C2, C3: a client contract, an `@Interface` struct named `Client` or `…Client`, takes no principal (a user, a
    /// maker, a session) as a parameter, and nothing it takes, gives or throws lacks a coder: no closure, no file
    /// address, no `any Error` (an untyped `throws` included). Not judged here: a struct of closures crossing it,
    /// which the router's coders will refuse once they check it.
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
            let visitor = ProductClientContractVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            return visitor.findings.map { finding in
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

/// Parameter names that name who is asking. `user` is not one: a contract may ask about a user who is not the asker
/// (`repositories(user: GitHub.Login)`), and a `User` type is still read as a principal.
internal let productPrincipalNames: Swift::Set<Swift::String> = ["principal", "maker", "session", "asker"]

/// Whether a written type names a principal: `User`, `Maker.ID`, `Session`.
internal func productNamesPrincipal(_ type: Swift::String) -> Swift::Bool {
    let components = type.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "_" }).map(Swift::String.init)
    let principals: Swift::Set<Swift::String> = ["Principal", "User", "Maker", "Session"]
    return components.first.map(principals.contains) ?? false
}

/// Why a value of `type` has no coder, or `nil` when it may cross.
internal func productCoderless(_ type: TypeSyntax) -> Swift::String? {
    let walker = ProductCoderlessWalker(viewMode: .sourceAccurate)
    walker.walk(type)
    return walker.reason
}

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

extension Lint.Rule {
    /// R1, R9, Q7: in a package something else depends on (a root), no target but a test target links a heavy package:
    /// a database driver, NIO or an HTTP server, http-server's Hummingbird bridge, a UI architecture library, or a
    /// system C library. A leaf, a package nested in the product's repository, is where they go. Nor does a root ship
    /// Test Support: no target but a test target or a Test Support target links a `… Test Support` (R13, X7), so an
    /// instance root ships no invented data. Nor does a root ask a dependency that a shipped target links for a heavy
    /// trait (`http-client` with `AsyncHTTPClient`): the trait reaches every consumer as the package does. A root that
    /// nothing depends on (an instance that is itself a leaf) disables the rule in its lint configuration.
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
            let nested = !manifestIsRootManifest(source)
            let traits = ProductHeavyTraitVisitor(viewMode: .sourceAccurate)
            traits.walk(source.tree)
            return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "heavy dependency") { graph in
                guard !productManifestIsLeaf(nested: nested, graph) else { return nil }
                return productHeavyDependencyFindings(graph) + productHeavyTraitFindings(traits, graph)
            }
        }
    )
}

internal func productHeavyTraitFindings(
    _ traits: ProductHeavyTraitVisitor,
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
    return traits.found.filter { shipped.contains($0.package) }.map { found in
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
    /// IS1: in a product's manifest (a root, a leaf, a host repository) `.defaultIsolation(MainActor.self)` sits only
    /// on an app leaf's UI targets (`SwiftUI`, `App`, `Intents`) and their tests, so in a nested package and never in
    /// a root manifest; every target enables `NonisolatedNonsendingByDefault` and `InferIsolatedConformances`; and the
    /// package states `swiftLanguageModes: [.v6]`. A setting in a `for target in package.targets` loop whose only condition is the
    /// target's type holds for every target.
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
            let settings = Product.Settings.Visitor(viewMode: .sourceAccurate)
            settings.walk(source.tree)
            let nested = !manifestIsRootManifest(source)
            return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "product isolation") {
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
    if !settings.languageModeSix, let position = graph.namePosition {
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

/// Whether `name` is an app leaf's UI target or a test of one: its role, before a `Tests`, is `SwiftUI`, `App` or
/// `Intents`.
internal func productIsInterfaceTarget(_ name: Swift::String) -> Swift::Bool {
    var words = name.split(separator: " ").map(Swift::String.init)
    if words.last == "Tests" { words.removeLast() }
    return words.last.map(ProductPlace.interfaceRoles.contains) ?? false
}

extension Lint.Rule {
    /// L1, L7, X5: features, views and adapters work through the product's client contracts. A Feature or SwiftUI
    /// target imports no store, schema, SQL or SQLite module and no Apple framework adapter, and an adapter imports no
    /// `Store`; in a manifest, a feature, view, adapter or store depends only on the roles its layer admits; and a test
    /// target in a product's root depends on no adapter that only a leaf may hold: a target or product whose last word
    /// is `WebKit`, `CloudKit`, `AppKit`, `UIKit` or `SwiftUI`. A root's tests never use a leaf.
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
            let nested = !manifestIsRootManifest(source)
            let tests = Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "layer import") { graph in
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

/// One observation of two halves of a rule over the same file: the findings of both, unmeasured when either is, and
/// applicable when either is.
internal func productMerged(_ first: Lint.Rule.Observation, _ second: Lint.Rule.Observation) -> Lint.Rule.Observation {
    let coverage: Lint.Rule.Coverage = first.coverage == .measured ? second.coverage : first.coverage
    let applicable = first.applicability == .applicable || second.applicability == .applicable
    return Lint.Rule.Observation(
        findings: first.findings + second.findings,
        coverage: coverage,
        applicability: applicable ? .applicable : .inapplicable
    )
}

/// The last words of an adapter that only a leaf may hold.
internal let productLeafAdapters: Swift::Set<Swift::String> = ["WebKit", "CloudKit", "AppKit", "UIKit", "SwiftUI"]

extension Lint.Rule {
    /// IS2: a product's root is nonisolated. In a root's targets that ship, and its `Test Support`, no `@MainActor`
    /// on a declaration, an extension, a closure or a conformance. An app leaf's targets (`SwiftUI`, `App`,
    /// `Intents`, hosts) choose the isolation and are not judged. A target of the root named `… App`, `… SwiftUI` or
    /// `… Intents` is judged: only a leaf makes such a target one of an app leaf.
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
    /// A product writes its pages, styles and drawings with the DSLs (html, css, svg), never as text. Outside tests:
    /// no `HTML.Raw(...)`, no string literal that holds CSS (a selector followed by `{ property: value`, an `@media`
    /// block) or markup (a tag of an HTML or SVG element, such as `<svg width="1">` or `<p>…</p>`; a placeholder
    /// such as `<path>` in a command's help is not one), and no class name passed as a literal string to
    /// `.attribute("class", ...)`. A text joined with `+` from literals is one finding. The packages that implement
    /// the DSLs are not products and are not linted with this rule.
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
                let visitor = ProductMarkupVisitor(viewMode: .sourceAccurate)
                visitor.walk(source.tree)
                return visitor.found.map { found in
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
    /// IS8: a product's own events are contracts, never `NotificationCenter`. Outside tests: no
    /// `NotificationCenter.default.post`, no notification name defined (`Notification.Name("…")`,
    /// `NSNotification.Name("…")`), no `DistributedNotificationCenter`, and no observer (`addObserver`,
    /// `notifications(named:)`, `publisher(for:)`) unless an adapter target observes a system notification, one whose
    /// name is the platform's own (`NSWorkspace.didWakeNotification`, `UIResponder.keyboardWillShowNotification`). An
    /// adapter target is one whose role is none of a product's other roles (`Census Power`, `Census Keyboard`). A name
    /// defined as `Self("…")` in `extension Notification.Name`, and a center held in a variable, are read too: a call
    /// is a center's by its signature (`post(name:…)`, `addObserver(forName:…)`, `notifications(named:)`).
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
                let visitor = ProductNotificationVisitor(adapter: place.adapter)
                visitor.walk(source.tree)
                return visitor.found.map { found in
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
    /// V1: every word a product's own code shows lives in `<Product> Words`. In a file that imports SwiftUI, outside
    /// `… Words` and test targets, the text given to `Text`, `Label`, `Button`, `.navigationTitle` or `.help` is not a
    /// string literal with words in it. A
    /// literal without letters (a format, a symbol) is allowed; a view takes its words from `<Product> Words`.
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
                let visitor = ProductWordVisitor(viewMode: .sourceAccurate)
                visitor.walk(source.tree)
                return visitor.literals.map { literal in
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
