#if Command
    internal import Path
    internal import Console
    internal import File_System
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Package
    internal import Package_Graph_Syntax
    internal import Rule
    internal import Rule_Definitions
    internal import Rule_Repository_Policy
    internal import SwiftParser
    package import SwiftSyntax
    internal import Synchronization
    internal import Lint_Rule_Package

    extension Lint.Rule {
        public static let `no primary target` = Lint.Rule(.`no primary target`) { source, severity in
            guard isPackageManifest(source) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let graph = Manifest.Graph(tree: source.tree)
            let coverage: Lint.Rule.Coverage =
                graph.unhandledSourceShape.map { .unmeasured(.unsupportedSourceShape($0)) } ?? .measured
            guard !graph.products.isEmpty, let name = graph.name, let position = graph.position else {
                return Lint.Rule.Observation(findings: [], coverage: coverage, applicability: .inapplicable)
            }
            guard let message = manifestNoPrimaryTargetMessage(graph, package: name) else {
                return Lint.Rule.Observation(findings: [], coverage: coverage)
            }
            let finding = source.record(
                at: position,
                severity: severity,
                identifier: "no primary target",
                message: message
            )
            return Lint.Rule.Observation(findings: [finding], coverage: coverage)
        }
    }

    extension Lint.Rule {
        public static let `product name` = Lint.Rule(.`product name`) { source, severity in
            guard isPackageManifest(source) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let graph = Manifest.Graph(tree: source.tree)
            let coverage: Lint.Rule.Coverage =
                graph.unhandledSourceShape.map { .unmeasured(.unsupportedSourceShape($0)) } ?? .measured
            guard let primary = graph.primaryProduct else {
                return Lint.Rule.Observation(findings: [], coverage: coverage, applicability: .inapplicable)
            }
            let findings = graph.products.filter { product in
                product.name != primary.name && !(product.name.hasPrefix(primary.name + " ") && product.name.count > primary.name.count + 1)
            }.map { product in
                return source.record(
                    at: product.position,
                    severity: severity,
                    identifier: "product name",
                    message: Guidance.Rule<Lint.Place>.`product name`.message(
                        here: "`\(product.name)` does not begin with `\(primary.name) `; name it `\(primary.name)` and its role in words."
                    )
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: coverage)
        }
    }

    extension Lint.Rule {
        public static let `stratum target` = Lint.Rule(.`stratum target`) { source, severity in
            guard isPackageManifest(source) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let graph = Manifest.Graph(tree: source.tree)
            let coverage: Lint.Rule.Coverage =
                graph.unhandledSourceShape.map { .unmeasured(.unsupportedSourceShape($0)) } ?? .measured
            var types: [Package.Concept: [Swift::String]] = [:]
            if let sources = ManifestPackageSources.of(source) {
                for (path, facts) in sources.facts {
                    for declaration in facts.declarations where declaration.isPublic && declaration.kind != .macro {
                        let owner = sources.target(containing: Path::Path(checking: path))?.name ?? ""
                        types[Package.Concept(type: declaration.path), default: []].append(owner)
                    }
                }
            }
            let findings = manifestStratumTargetFindings(graph, types: types).map { finding in
                return source.record(
                    at: finding.position,
                    severity: severity,
                    identifier: "stratum target",
                    message: Guidance.Rule<Lint.Place>.`stratum target`.message(here: finding.here)
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: coverage)
        }
    }

    extension Lint.Rule {

        public static let `package policy revision 1` = `package policy revision 1`(fork: false)

        public static let `package policy revision 1 in fork` = `package policy revision 1`(fork: true)

        internal static func `package policy revision 1`(fork: Swift::Bool) -> Lint.Rule {
            let definition = Guidance.Rule<Lint.Place>.`package policy revision 1`
            return Lint.Rule(
                definition,
                default: .error,
                observe: { source, severity in
                    guard isPackageManifest(source) else {
                        return Lint.Rule.Observation(
                            findings: [],
                            coverage: .measured,
                            applicability: .inapplicable
                        )
                    }

                    let inspection = ManifestPackagePolicyInspection(source.tree, fork: fork)
                    if let reason = inspection.unmeasuredReason {
                        return Lint.Rule.Observation(
                            findings: [],
                            coverage: .unmeasured(.unsupportedSourceShape(reason))
                        )
                    }

                    let location = Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: 1,
                        column: 1
                    )
                    var findings: [Diagnostic.Record] = []

                    func require(
                        _ condition: Swift::Bool,
                        _ name: Swift::String,
                        _ values: [Swift::String: Swift::String] = [:]
                    ) {
                        guard !condition else { return }
                        findings.append(
                            Diagnostic.Record(
                                location: location,
                                severity: severity,
                                identifier: "package policy revision 1",
                                message: definition.message(case: name, values)
                            )
                        )
                    }

                    require(inspection.toolsVersionIs64, "tools version")
                    require(inspection.languageModeIsV6, "language mode")
                    for platform in inspection.applePlatformsNotAtV27.sorted() {
                        require(false, "platform", ["platform": "\(platform)"])
                    }
                    if inspection.hasOrdinaryTargets {
                        for setting in inspection.missingOrdinaryTargetSettings.sorted() {
                            require(false, "target setting", ["setting": "\(setting)"])
                        }
                    }

                    return Lint.Rule.Observation(findings: findings, coverage: .measured)
                }
            )
        }
    }

    extension Lint.Rule {
        public static let `commercial license in private repository` =
            Lint.Rule(.`commercial license in private repository`) { _ in nil }

        public static let `commercial license` = Lint.Rule(.`commercial license`) { source in
            guard Manifest.isRoot(path: source.path), source.index.license != .unread else { return nil }
            guard !source.index.documents.contains(Rule::Rule.Markdown.commercialLicense) else { return [] }
            return [Lint.Rule.Site(at: AbsolutePosition(utf8Offset: 0))]
        }
    }

    extension Lint.Rule {
        public static let `trait conditional product dependency` = Lint.Rule(
            .`trait conditional product dependency`,
            repair: { source in
                guard isPackageManifest(source)
                else { return .unchanged }
                let sources = ManifestPackageSources.of(source)
                let graph = Manifest.Graph(tree: source.tree)
                guard graph.unhandledSourceShape == nil else { return .unchanged }
                let repairs = manifestTraitConditionalProductDependencyRepairs(graph) { target in
                    manifestTargetSourceGate(target, in: sources, declared: Swift::Set(graph.traits))
                }
                guard let contents = manifestTraitConditionalProductDependencyFixed(source.tree, repairs: repairs)
                else { return .unchanged }
                return .edits([.rewrite(path: source.path, contents: contents)])
            },
            observe: { source, severity in
                let sources = ManifestPackageSources.of(source)
                return Lint.Rule.observation(
                    manifest: source,
                    severity: severity,
                    identifier: "trait conditional product dependency"
                ) { graph in
                    manifestTraitConditionalProductDependencyFindings(graph) { target in
                        manifestTargetSourceGate(target, in: sources, declared: Swift::Set(graph.traits))
                    }
                }
            }
        )
    }

    extension Lint.Rule {
        public static let `markdown file` = Lint.Rule(.`markdown file`) { source in
            Rule::Rule.Markdown.stray(source.index.documents, packages: source.index.packages).map { document in
                Lint.Rule.Site(
                    at: AbsolutePosition(utf8Offset: 0),
                    found: "`\(document)` is prose outside a package's README.md."
                )
            }
        }
    }

    extension Lint.Rule {
        package static func observation(
            manifest source: borrowing Lint.Source.Parsed,
            severity: Diagnostic.Severity,
            definition: Guidance.Rule<Lint.Place>,
            sites: (Manifest.Graph) -> [Lint.Rule.Site]?
        ) -> Lint.Rule.Observation {
            observation(manifest: source, severity: severity, identifier: definition.id) { graph in
                sites(graph)?.map { site in
                    (
                        position: site.position,
                        message: site.named.map { definition.message(case: $0, site.values) }
                            ?? definition.message(site.found, here: site.here, fix: site.fix)
                    )
                }
            }
        }

        package static func observation(
            manifest source: borrowing Lint.Source.Parsed,
            severity: Diagnostic.Severity,
            identifier: Swift::String,
            findings: (Manifest.Graph) -> [(position: AbsolutePosition, message: Swift::String)]?
        ) -> Lint.Rule.Observation {
            guard isPackageManifest(source)
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let graph = Manifest.Graph(tree: source.tree)
            let coverage: Lint.Rule.Coverage =
                graph.unhandledSourceShape.map { .unmeasured(.unsupportedSourceShape($0)) } ?? .measured
            guard let found = findings(graph) else {
                return Lint.Rule.Observation(findings: [], coverage: coverage, applicability: .inapplicable)
            }
            let records = found.map { finding in
                return source.record(
                    at: finding.position,
                    severity: severity,
                    identifier: identifier,
                    message: finding.message
                )
            }
            return Lint.Rule.Observation(findings: records, coverage: coverage)
        }
    }

    extension Lint.Rule {

        public static let `target import edge` = Lint.Rule(.`target import edge`) { source in
            packageTargetImportEdgeSites(source: source)
        }
    }

    package let platformFrameworks: Swift::Set<Swift::String> = [
        "AppKit", "UIKit", "SwiftUI", "Cocoa", "WatchKit", "TVUIKit", "AVFoundation", "AVFAudio", "AVKit",
        "ScreenCaptureKit", "WebKit", "CloudKit", "Metal", "MetalKit", "Vision", "VisionKit", "Speech", "PhotosUI",
        "Photos", "PDFKit", "QuickLook", "StoreKit", "MapKit", "CoreLocation", "CoreMedia", "CoreVideo", "CoreImage",
        "CoreText", "QuartzCore", "Quartz", "ImageIO", "CoreGraphics", "RealityKit", "ARKit", "SceneKit", "SpriteKit",
        "GameController", "MediaPlayer", "Contacts", "EventKit", "UserNotifications", "AppIntents", "WidgetKit",
        "ActivityKit", "CoreBluetooth", "CoreMotion", "HealthKit", "HomeKit", "LocalAuthentication",
        "AuthenticationServices", "CoreSpotlight", "CoreML", "NaturalLanguage", "FoundationModels",
    ]

    package let packageTargetImportEdgeToolchainModules: Swift::Set<Swift::String> = platformFrameworks.union([
        "Swift", "Testing", "XCTest", "Foundation", "FoundationEssentials",
        "Dispatch", "os", "Darwin", "Glibc", "Musl", "Bionic", "WinSDK", "Android",
        "Observation", "Synchronization", "Builtin", "CRT", "ucrt",
        "SwiftShims", "DistributedActors", "Distributed", "RegexBuilder",
        "StringProcessing", "CoreFoundation", "ObjectiveC", "simd", "Accelerate",
        "FoundationNetworking", "FoundationXML", "FoundationInternationalization",
        "SwiftUI", "AppKit", "UIKit", "WebKit", "Network", "Security", "CryptoKit",
        "CoreGraphics", "CoreImage", "ImageIO", "UniformTypeIdentifiers", "AVFoundation", "Combine",
        "CoreText", "QuartzCore", "CoreServices", "OSLog", "SystemConfiguration",
        "ScreenCaptureKit", "CoreVideo", "CoreMedia", "Metal", "MetalKit", "AVFAudio", "Speech",
        "Vision", "VisionKit", "Cocoa", "Quartz", "QuickLook", "PDFKit", "PhotosUI", "CoreData",
        "SwiftData", "CloudKit", "CoreLocation", "CoreSpotlight", "CoreTransferable", "Contacts",
        "AppIntents", "BackgroundTasks", "FoundationModels", "JavaScriptCore", "MetricKit",
        "ServiceManagement", "StoreKit", "TabularData", "TipKit", "UserNotifications", "QuickLookThumbnailing",
    ])

    internal func packageTargetImportEdgeDependencyManifests(
        root: Swift::String,
        manifest: PackageTargetImportEdgeManifest
    ) -> (paths: [Swift::String], unread: [Swift::String]) {
        var paths: [Swift::String] = []
        var unread: [Swift::String] = []
        for relative in manifest.pathDependencies {
            let candidate = root + "/" + relative + "/Package.swift"
            if Lint.Rule.Scope.File.isFile(candidate) { paths.append(candidate) } else { unread.append(relative) }
        }
        for url in manifest.urlDependencies {
            var trimmed = url
            while trimmed.hasSuffix("/") { trimmed.removeLast() }
            let parts = trimmed.split(separator: "/").map(Swift::String.init)
            let tail = parts.suffix(2)
            guard tail.count == 2, let organization = tail.first, var name = tail.last else {
                unread.append(url)
                continue
            }
            if name.hasSuffix(".git") { name = Swift::String(name.dropLast(4)) }
            let candidates = [
                root + "/../../" + organization + "/" + name + "/Package.swift",
                root + "/.build/checkouts/" + name + "/Package.swift",
                root + "/.build/checkouts/" + name.lowercased() + "/Package.swift",
            ]
            if let found = candidates.first(where: Lint.Rule.Scope.File.isFile) { paths.append(found) } else { unread.append(name) }
        }
        return (paths, unread)
    }

    internal func packageTargetImportEdgeUnreadLine(root: Swift::String, unread: [Swift::String]) -> Swift::String {
        "target import edge: \(root): could not read the manifest of \(unread.joined(separator: ", ")) "
            + "(no sibling checkout, no .build/checkouts); imports of this package are not checked\n"
    }

    // SAFETY: guards the roots whose unread dependencies the run said already, shared by lint checks running in parallel.
    private let packageTargetImportEdgeSaid = Mutex<Swift::Set<Swift::String>>([])

    internal func packageTargetImportEdgeSayUnread(root: Swift::String, unread: [Swift::String]) {
        guard packageTargetImportEdgeSaid.withLock({ $0.insert(root).inserted }) else { return }
        Console.Output.error(packageTargetImportEdgeUnreadLine(root: root, unread: unread))
    }

    internal func packageTargetImportEdgeSites(source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {

        let runPath = Swift::String(describing: source.path)
        guard runPath == "Package.swift" || runPath.hasSuffix("/Package.swift") else { return [] }

        let filePath = source.file.name.id
        let root = filePath.hasSuffix("/Package.swift") ? Swift::String(filePath.dropLast("/Package.swift".count)) : ""
        guard !root.isEmpty, Lint.Rule.Scope.File.isDirectory(root) else {
            return packageTargetImportEdgeIndexSites(source: source)
        }

        let visitor = PackageTargetImportEdgeManifestVisitor(tree: source.tree)
        let manifest = visitor.manifest

        let reading = packageTargetImportEdgeDependencyManifests(root: root, manifest: manifest)
        let dependencyManifestPaths = reading.paths
        let unresolvableDependencies = !reading.unread.isEmpty
        if unresolvableDependencies { packageTargetImportEdgeSayUnread(root: root, unread: reading.unread) }

        var dependencyProducts: [Swift::String: Swift::Set<Swift::String>] = [:]
        for manifestPath in dependencyManifestPaths {
            guard let text = Lint.Rule.Scope.File.text(at: manifestPath) else { continue }
            let tree = Parser.parse(source: text)
            let dependencyVisitor = PackageTargetImportEdgeManifestVisitor(tree: tree)
            for (product, members) in dependencyVisitor.manifest.products {
                dependencyProducts[product, default: []].formUnion(members)
            }
        }

        let samePackageTargets = Swift::Set(manifest.targets.map(\.name))
        var sites: [Lint.Rule.Site] = []

        for target in manifest.targets {
            let sourceDirectory: Swift::String
            if let explicit = target.explicitPath?.portable {
                sourceDirectory = root + "/" + explicit
            } else {
                let base = target.kind == .testTarget ? "Tests" : "Sources"
                sourceDirectory = root + "/" + base + "/" + target.name
            }
            guard Lint.Rule.Scope.File.isDirectory(sourceDirectory) else { continue }

            var allowed: Swift::Set<Swift::String> = [Package::Package.Module(of: target.name).name]
            for dependency in target.dependencies {
                switch dependency {
                case .target(let name):
                    allowed.insert(Package::Package.Module(of: name).name)

                case .product(let name):
                    if let members = dependencyProducts[name] {
                        allowed.formUnion(members)
                    } else {

                        allowed.insert(Package::Package.Module(of: name).name)
                    }

                case .byName(let name):
                    if samePackageTargets.contains(name) {
                        allowed.insert(Package::Package.Module(of: name).name)
                    } else {
                        if let members = dependencyProducts[name] {
                            allowed.formUnion(members)
                        }
                        allowed.insert(Package::Package.Module(of: name).name)
                    }
                }
            }

            var sightings: [Swift::String: (Swift::String, Swift::Int)] = [:]
            let sources: File.Directory
            do throws(File.Path.Error) {
                sources = try File.Directory(validating: sourceDirectory)
            } catch {
                continue
            }
            let skipped = target.uncompiled.map { sources.path.string + "/" + $0 }
            for swiftFile in Lint.Rule.Scope.File.sources(under: sources)
            where !skipped.contains(where: { swiftFile == $0 || swiftFile.hasPrefix($0 + "/") }) {
                guard let text = Lint.Rule.Scope.File.text(at: swiftFile) else { continue }
                let tree = Parser.parse(source: text)
                let converter = SourceLocationConverter(fileName: swiftFile, tree: tree)
                let importVisitor = PackageTargetImportEdgeImportVisitor(tree: tree, converter: converter)
                let inside: File.Path?
                do throws(File.Path.Error) {
                    inside = try File.Path(swiftFile).relative(to: try File.Path(root))
                } catch {
                    inside = nil
                }
                let relative = inside?.string ?? swiftFile
                for (module, line) in importVisitor.imports where sightings[module] == nil {
                    sightings[module] = (relative, line)
                }
            }

            for module in sightings.keys.sorted() {
                guard let (relative, line) = sightings[module] else { continue }
                if packageTargetImportEdgeToolchainModules.contains(module) { continue }
                if module.hasPrefix("_") { continue }
                if allowed.contains(module) { continue }
                if unresolvableDependencies { continue }
                sites.append(
                    Lint.Rule.Site(
                        at: target.position,
                        here: packageTargetImportEdgeDetail(relative: relative, line: line, target: target.name, module: module)
                    )
                )
            }
        }
        return sites
    }

    extension Lint.Rule {
        public static let `agpl license in private repository` =
            Lint.Rule(.`agpl license in private repository`) { _ in nil }

        public static let `agpl license` = Lint.Rule(.`agpl license`) { source in
            guard Manifest.isRoot(path: source.path), source.index.license != .unread else { return nil }
            let start = AbsolutePosition(utf8Offset: 0)
            switch source.index.license {
            case .text(let text) where manifestLicenseNormalized(text).contains(manifestLicenseCanonical):
                return []

            case .text(let text) where manifestLicenseNamesUpstreamHolder(text):
                return []

            case .text:
                return [Lint.Rule.Site(at: start, case: "incomplete terms")]

            case .unread, .absent:
                return [Lint.Rule.Site(at: start, case: "no file")]
            }
        }
    }

    package let manifestLicenseOwnHolders: [Swift::String] = [
        "coen ten thije boonkkamp",
        "swift institute",
        "the swift institute",
        "free software foundation",
    ]

    internal func manifestLicenseNamesUpstreamHolder(_ text: Swift::String) -> Swift::Bool {
        text.split(separator: "\n").contains { line in
            var rest = Swift::Substring(manifestLicenseNormalized(Swift::String(line)))
            guard rest.hasPrefix("copyright ") else { return false }
            rest = rest.dropFirst("copyright ".count)
            if rest.hasPrefix("(c) ") {
                rest = rest.dropFirst(4)
            } else if rest.hasPrefix("© ") {
                rest = rest.dropFirst(2)
            } else if rest.first?.isNumber != true {
                return false
            }
            let holder = rest.drop { $0.isNumber || $0 == "-" || $0 == "," || $0 == " " }
            guard holder.first?.isLetter == true else { return false }
            return !manifestLicenseOwnHolders.contains { holder.hasPrefix($0) }
        }
    }

    internal func manifestLicenseNormalized(_ text: Swift::String) -> Swift::String {
        var result = ""
        var pendingSpace = false
        for character in text.lowercased() {
            if character.isWhitespace || character == "*" || character == "_" || character == "#" {
                pendingSpace = !result.isEmpty
            } else {
                if pendingSpace { result.append(" ") }
                pendingSpace = false
                result.append(character)
            }
        }
        return result
    }

    package let manifestLicenseCanonical: Swift::String = manifestLicenseNormalized(agpl)

    extension Lint.Rule {
        public static let `canonical settings tail` = `canonical settings tail`(fork: false)

        public static let `canonical settings tail in fork` = `canonical settings tail`(fork: true)

        internal static func `canonical settings tail`(fork: Swift::Bool) -> Lint.Rule {
            let definition = Guidance.Rule<Lint.Place>.`canonical settings tail`(fork: fork)
            return Lint.Rule(
                definition,
                repair: { source in
                    guard isPackageManifest(source) else { return .unchanged }
                    let text = source.tree.description
                    let tail = text.range(of: manifestCanonicalSettingsTailHead).map { Swift::String(text[$0.lowerBound...]) }
                    let own = fork ? tail.flatMap { manifestSettingsLoops($0)?.own } : tail
                    return
                        if manifestCanonicalSettingsTailHolds(tail, fork: fork)
                    {
                        .unchanged
                    } else if let tail, tail.contains(".treatWarning(") {
                        .refused(.ambiguousRepair("the tail keeps a diagnostic a warning, which a rewrite can drop"))
                    } else if let own, let dropped = manifestCanonicalSettingsTailDropped(own) {
                        .refused(.ambiguousRepair("the tail holds \(dropped), which the canonical tail drops; it can change what the package's code is"))
                    } else if let contents = fork ? manifestCanonicalSettingsTailForkRewrite(text) : manifestCanonicalSettingsTailRewrite(text) {
                        .edits([.rewrite(path: source.path, contents: contents)])
                    } else {
                        .refused(.ambiguousRepair("code follows the settings loop, or the loop is unbalanced"))
                    }
                },
                observe: { source, severity in
                    guard isPackageManifest(source) else {
                        return Lint.Rule.Observation(
                            findings: [],
                            coverage: .measured,
                            applicability: .inapplicable
                        )
                    }
                    let text = source.tree.description
                    let tail = text.range(of: manifestCanonicalSettingsTailHead).map { Swift::String(text[$0.lowerBound...]) }
                    guard !manifestCanonicalSettingsTailHolds(tail, fork: fork) else {
                        return Lint.Rule.Observation(findings: [], coverage: .measured)
                    }
                    let line =
                        text.range(of: manifestCanonicalSettingsTailHead)
                        .map { text[..<$0.lowerBound].count(where: { $0 == "\n" }) + 1 } ?? 1
                    let found = tail == nil ? "missing" : "drifted"
                    return Lint.Rule.Observation(
                        findings: [
                            Diagnostic.Record(
                                location: Source.Location(
                                    fileID: source.file.name.id,
                                    filePath: source.file.name.path,
                                    line: Text.Line.Number(UInt(line)),
                                    column: Text.Line.Column(_unchecked: Cardinal(UInt(1)))
                                ),
                                severity: severity,
                                identifier: "canonical settings tail",
                                message: definition.message(case: found)
                            )
                        ],
                        coverage: .measured
                    )
                }
            )
        }
    }

    @usableFromInline
    internal let manifestCanonicalSettingsTailHead: Swift::String = "for target in package.targets"

    internal let manifestCanonicalSettingsTail: Swift::String = canonicalSettingsTailText

    internal func manifestCanonicalSettingsTailNormalized(_ text: Swift::String?) -> Swift::String? {
        text.map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
    }

    internal func manifestCanonicalSettingsTailRewrite(_ text: Swift::String) -> Swift::String? {
        guard let head = text.range(of: manifestCanonicalSettingsTailHead) else {
            return Swift::String(text.reversed().drop(while: \.isWhitespace).reversed())
                + "\n\n" + manifestCanonicalSettingsTail
        }
        var depth = 0
        for index in text[head.lowerBound...].indices {
            switch text[index] {
            case "{":
                depth += 1

            case "}":
                depth -= 1
                if depth == 0 {
                    return text[text.index(after: index)...].allSatisfy(\.isWhitespace)
                        ? Swift::String(text[..<head.lowerBound]) + manifestCanonicalSettingsTail
                        : nil
                }

            default:
                break
            }
        }
        return nil
    }

    internal func manifestCanonicalSettingsTailDropped(_ tail: Swift::String) -> Swift::String? {
        let canonical = manifestCanonicalSettingsTailNormalized(manifestCanonicalSettingsTail) ?? ""
        let harmless = [".enableUpcomingFeature(", ".strictMemorySafety(", ".treatAllWarnings("]
        var rest = Swift::Substring(tail)
        while let start = rest.range(of: "\n") {
            rest = rest[start.upperBound...]
            let line = rest.prefix { $0 != "\n" }.trimmingPrefix(while: \.isWhitespace)
            guard line.hasPrefix("."), !harmless.contains(where: { line.hasPrefix($0) }) else { continue }
            let setting = Swift::String(line.reversed().drop { $0 == "," || $0.isWhitespace }.reversed())
            guard !canonical.contains(manifestCanonicalSettingsTailNormalized(setting) ?? setting) else { continue }
            return "`\(setting)`"
        }
        return nil
    }

    extension Lint.Rule {
        public static let `target kind` = Lint.Rule(.`target kind`, suppression: .next) { source, severity in
            let root = Lint.Rule.Scope.File.root(of: source)
            return Lint.Rule.observation(manifest: source, severity: severity, definition: .`target kind`) { graph in
                guard graph.primaryProduct != nil, !graph.dependencies.contains(where: { $0.path == ".." }) else {
                    return nil
                }
                return manifestTargetKindSites(graph) { target in
                    guard let root, let folder = target.directory?.path.portable else { return false }
                    return Lint.Rule.Scope.File.isDirectory(root + "/" + folder + "/include")
                }
            }
        }
    }

    internal func manifestTargetKindSites(
        _ graph: Manifest.Graph,
        headers: (Manifest.Graph.Target) -> Swift::Bool
    ) -> [Lint.Rule.Site] {
        var sites: [Lint.Rule.Site] = []
        for target in graph.targets where target.kind != .test && (target.c || (target.kind == .regular && headers(target))) {
            guard !target.name.hasSuffix(" Shims") else { continue }
            sites.append(
                Lint.Rule.Site(
                    at: target.position,
                    here: "`\(target.name)` is a C target; name it `… Shims` and keep logic "
                        + "out of it, or move the C code into a package of its own."
                )
            )
        }
        for product in graph.products where product.dynamic {
            sites.append(
                Lint.Rule.Site(
                    at: product.position,
                    case: "dynamic library",
                    ["name": product.name]
                )
            )
        }
        for product in graph.executables {
            sites.append(
                Lint.Rule.Site(
                    at: product.position,
                    case: "executable product",
                    ["name": product.name]
                )
            )
        }
        return sites
    }

    extension Lint.Rule {
        public static let `test support dependency` = Lint.Rule(.`test support dependency`) { source, severity in
            let root = manifestPackageRoot(source)
            return Lint.Rule.observation(manifest: source, severity: severity, definition: .`test support dependency`) {
                manifestTestSupportDependencySites($0, root: root)
            }
        }
    }

    internal func manifestIsTestSupport(_ name: Swift::String) -> Swift::Bool {
        name == "Test Support" || name.hasSuffix(" Test Support")
    }

    internal func manifestIsEmbeddedTests(_ target: Manifest.Graph.Target) -> Swift::Bool {
        target.kind == .executable && (target.name == "Embedded Tests" || target.name.hasSuffix(" Embedded Tests"))
    }

    internal func manifestCheckout(of dependency: Manifest.Graph.Dependency, root: Swift::String) -> Swift::String? {
        let checkouts =
            dependency.path.map { [root + "/" + $0.portable] }
            ?? [root + "/../" + dependency.identity, root + "/.build/checkouts/" + dependency.identity]
        return checkouts.first { Lint.Rule.Scope.File.isFile($0 + "/Package.swift") }
    }

    internal func manifestTestSupportDependencySites(
        _ graph: Manifest.Graph,
        root: Swift::String?
    ) -> [Lint.Rule.Site] {
        var sites: [Lint.Rule.Site] = []
        for target in graph.targets where target.kind != .test && !manifestIsEmbeddedTests(target) {
            let support = manifestIsTestSupport(target.name)
            for edge in target.edges {
                switch edge.reference {
                case .target(let name):
                    guard !support, manifestIsTestSupport(name) else { continue }
                    sites.append(
                        Lint.Rule.Site(
                            at: edge.position,
                            here: "`\(target.name)` is not a test target and depends on `\(name)`; move what it needs "
                                + "into a library target, or the dependency into a test target."
                        )
                    )

                case .product(let name, let package):
                    if support, !manifestIsTestSupport(name) {
                        guard let root, let offered = graph.support(giving: .init(_unchecked: name), of: package, root: root)
                        else { continue }
                        sites.append(
                            Lint.Rule.Site(
                                at: edge.position,
                                here: "`\(target.name)` depends on `\(name)` of `\(package)`, which is not a Test "
                                    + "Support product; take `\(offered)` of `\(package)`, which gives its module."
                            )
                        )
                    } else if !support, manifestIsTestSupport(name) {
                        sites.append(
                            Lint.Rule.Site(
                                at: edge.position,
                                here: "`\(target.name)` is not a test target and depends on `\(name)` of `\(package)`; "
                                    + "shipped code that links Test Support ships invented data."
                            )
                        )
                    }
                }
            }
        }
        return sites
    }

    extension Lint.Rule {
        public static let `unnamed product trait` = Lint.Rule(.`unnamed product trait`) { source, severity in
            let root = manifestPackageRoot(source)
            return Lint.Rule.observation(manifest: source, severity: severity, definition: .`unnamed product trait`) { graph in
                guard let root else { return [] }
                return manifestUnnamedProductTraitSites(graph, root: root)
            }
        }
    }

    internal func manifestTargetTraitGate(
        of target: Manifest.Graph.Target,
        in graph: Manifest.Graph,
        checkout: Swift::String
    ) -> Swift::Set<Swift::String> {
        guard let folder = target.directory?.path.portable else { return [] }
        let directory: File.Directory
        do { directory = try File.Directory(validating: checkout + "/" + folder) } catch { return [] }
        var gates: [Package.Trait.Gate] = []
        for path in Lint.Rule.Scope.File.sources(under: directory) {
            guard let text = Lint.Rule.Scope.File.text(at: Swift::String(path.map { $0 == "\\" ? "/" : $0 })) else { return [] }
            gates.append(Package.Trait.Gate(source: text))
        }
        return Package.Trait.Gate.traits(of: gates, declared: Swift::Set(graph.traits))
    }

    internal func manifestUnnamedProductTraitSites(
        _ graph: Manifest.Graph,
        root: Swift::String
    ) -> [Lint.Rule.Site] {
        var sites: [Lint.Rule.Site] = []
        for dependency in graph.dependencies {
            guard let checkout = manifestCheckout(of: dependency, root: root),
                let upstream = ManifestPackageSources.graph(root: checkout)
            else { continue }
            var judged: Swift::Set<Swift::String> = []
            let products = Swift::Dictionary(upstream.products.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
            for target in graph.targets {
                for edge in target.edges {
                    guard case .product(let product, let package) = edge.reference,
                        package.lowercased() == dependency.identity || package.lowercased() == dependency.name,
                        judged.insert(product).inserted,
                        let declared = products[product]
                    else { continue }
                    for name in declared.targets {
                        guard let owner = upstream.target(named: name) else { continue }
                        let gate = manifestTargetTraitGate(of: owner, in: upstream, checkout: checkout)
                        let requirement = Manifest.Traits.Requirement(product: .init(_unchecked: product), target: name, traits: gate, isNamed: false)
                        guard !gate.isEmpty, !requirement.isMet(by: dependency.requested) else { continue }
                        let traits = requirement.traits.sorted().map { "`\($0)`" }.joined(separator: " or ")
                        sites.append(
                            Lint.Rule.Site(
                                at: edge.position,
                                here: "`\(target.name)` takes `\(product)` of "
                                    + "`\(dependency.identity)`, whose target `\(name)` is behind the trait \(traits), and "
                                    + "the declaration of `\(dependency.identity)` does not name it: without the trait "
                                    + "the module is empty, and its names are not found."
                            )
                        )
                        break
                    }
                }
            }
        }
        return sites
    }

    extension Lint.Rule {
        public static let `unused package dependency` = Lint.Rule(.`unused package dependency`) { source, severity in
            let nested = !Manifest.isRoot(source)
            return Lint.Rule.observation(manifest: source, severity: severity, definition: .`unused package dependency`) {
                nested ? nil : manifestUnusedPackageDependencySites($0)
            }
        }
    }

    internal func manifestUnusedPackageDependencySites(
        _ graph: Manifest.Graph
    ) -> [Lint.Rule.Site] {
        var used = graph.pluginPackages
        for target in graph.targets {
            for edge in target.edges {
                if case .product(_, let package) = edge.reference { used.insert(package.lowercased()) }
            }
        }
        return graph.dependencies.filter { dependency in
            !used.contains(dependency.identity) && !(dependency.name.map(used.contains) ?? false)
        }.map { dependency in
            Lint.Rule.Site(
                at: dependency.position,
                case: dependency.traits ? "unused with traits" : "unused",
                ["dependency": dependency.identity]
            )
        }
    }

    internal func manifestPackageRoot(_ source: borrowing Lint.Source.Parsed) -> Swift::String? {
        if let root = Lint.Rule.Scope.File.root(of: source) { return root }
        let file = Swift::String(source.file.name.id.map { $0 == "\\" ? "/" : $0 })
        let relative = ManifestPackageSources.relative(source)
        guard !relative.isEmpty, file == "./" + relative else { return nil }
        return "."
    }

    extension Lint.Rule {
        public static let `package name affix` = Lint.Rule(.`package name affix`) { source, severity in
            Lint.Rule.observation(manifest: source, severity: severity, definition: .`package name affix`) { graph in
                guard let name = graph.name, let position = graph.position,
                    name.lowercased().hasPrefix("swift-") || name.lowercased().hasSuffix("-standard")
                else { return [] }
                return [Lint.Rule.Site(at: position, here: "Rename `\(name)` to its concept.")]
            }
        }
    }

    extension Lint.Rule {
        public static let `package readme` = Lint.Rule(.`package readme`) { source in
            let folders = [""] + source.index.packages.filter { !$0.split(separator: "/").contains("Tests") }.sorted()
            let missing = folders.filter { !source.index.documents.contains($0.isEmpty ? "README.md" : $0 + "/README.md") }
            return missing.map { folder in
                Lint.Rule.Site(
                    at: AbsolutePosition(utf8Offset: 0),
                    here: (folder.isEmpty ? "The repository's root" : "The leaf `\(folder)`") + " has none; add one."
                )
            }
        }
    }

    internal func packageTargetImportEdgeDetail(
        relative: Swift::String,
        line: Swift::Int,
        target: Swift::String,
        module: Swift::String
    ) -> Swift::String {
        "Here: \(relative):\(line): target '\(target)' imports '\(module)'."
    }

    internal func packageTargetImportEdgeIndexSites(source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
        let visitor = PackageTargetImportEdgeManifestVisitor(tree: source.tree)
        let manifest = visitor.manifest
        guard manifest.pathDependencies.isEmpty, manifest.urlDependencies.isEmpty else { return [] }
        var sites: [Lint.Rule.Site] = []
        for target in manifest.targets {
            let base = (target.kind == .testTarget ? "Tests/" : "Sources/") + target.name + "/"
            var allowed: Swift::Set<Swift::String> = [Package::Package.Module(of: target.name).name]
            for dependency in target.dependencies {
                switch dependency {
                case .target(let name), .product(let name), .byName(let name):
                    allowed.insert(Package::Package.Module(of: name).name)
                }
            }
            let skipped = target.uncompiled.map { base + $0 }
            for path in source.index.imports.keys.sorted(by: { $0.portable < $1.portable })
            where path.portable.hasPrefix(base)
                && !skipped.contains(where: { path.portable == $0 || path.portable.hasPrefix($0 + "/") })
            {
                for site in source.index.imports[path] ?? [] {
                    let module = site.module
                    guard !allowed.contains(module), !packageTargetImportEdgeToolchainModules.contains(module),
                        !module.hasPrefix("_")
                    else { continue }
                    sites.append(
                        Lint.Rule.Site(
                            at: target.position,
                            here: packageTargetImportEdgeDetail(
                                relative: path.portable,
                                line: Swift::Int(site.line.underlying),
                                target: target.name,
                                module: module
                            )
                        )
                    )
                }
            }
        }
        return sites
    }

    extension Lint.Rule {
        public static let `package cycle` = Lint.Rule(.`package cycle`) { source, severity in
            let root = Lint.Rule.Scope.File.root(of: source)
            return Lint.Rule.observation(manifest: source, severity: severity, definition: .`package cycle`) { graph in
                guard Manifest.isRoot(path: source.path), let name = graph.name?.lowercased() else {
                    return nil
                }
                let identity = root.flatMap { $0.split(separator: "/").last.map { Swift::String($0).lowercased() } }
                let own = Swift::Set([name] + (identity.map { [$0] } ?? []))
                return graph.dependencies.compactMap { dependency in
                    let back: Swift::Bool
                    if own.contains(dependency.identity) {
                        back = true
                    } else if let root {
                        let places = [root + "/.build/checkouts/", root + "/../"]
                        let other = places.lazy.compactMap { ManifestPackageSources.graph(root: $0 + dependency.identity) }.first
                        back = other?.dependencies.contains { own.contains($0.identity) || own.contains($0.name ?? "") } ?? false
                    } else {
                        back = false
                    }
                    guard back else { return nil }
                    return Lint.Rule.Site(
                        at: dependency.position,
                        here: "`\(name)` depends on `\(dependency.identity)`, which depends on `\(name)`; one "
                            + "package holds the glue, or the shared part moves down into a third."
                    )
                }
            }
        }
    }

    extension Lint.Rule {
        public static let `standard name` = Lint.Rule(.`standard name`) { source, severity in
            let orphan = source.place.repository?.orphan
            return Lint.Rule.observation(manifest: source, severity: severity, definition: .`standard name`) { graph in
                guard Manifest.isRoot(path: source.path), let name = graph.name,
                    let position = graph.position
                else { return nil }
                let lowercase = name.allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "-" }
                let spelled = standardNameSpelled(name)
                var sites: [Lint.Rule.Site] = []
                if !lowercase || !standardNameHasPrimary(graph, named: name) {
                    sites.append(
                        Lint.Rule.Site(at: position, case: "no standard target", ["name": name, "spelled": spelled.uppercased()])
                    )
                }
                if let orphan {
                    sites.append(
                        Lint.Rule.Site(
                            at: position,
                            case: "number without a family",
                            ["name": name, "number": orphan.number, "family": orphan.family]
                        )
                    )
                }
                return sites
            }
        }
    }

    private func standardNameSpelled(_ name: Swift::String) -> Swift::String {
        ManifestVendor(Package.Name(_unchecked: name))?.claim.joined(separator: " ")
            ?? Swift::String((Rule.Repository.Name.namespace(name) ?? name).map { $0 == "-" ? " " : $0 })
    }

    private func standardNameHasPrimary(_ graph: Manifest.Graph, named name: Swift::String) -> Swift::Bool {
        let spelled = standardNameSpelled(name)
        return graph.targets.contains { target in
            target.kind == .regular && Swift::String(target.name.lowercased().map { $0 == "-" ? " " : $0 }) == spelled
        }
    }

    extension Lint.Rule {
        public static let `ui test target` = Lint.Rule(.`ui test target`) { source, severity in
            Lint.Rule.observation(manifest: source, severity: severity, definition: .`ui test target`) { graph in
                graph.targets.filter { $0.kind == .test && ($0.name == "UI Tests" || $0.name.hasSuffix(" UI Tests")) }
                    .map { target in
                        Lint.Rule.Site(at: target.position, here: "Fold `\(target.name)` into the feature's tests.")
                    }
            }
        }
    }

    extension Lint.Rule {
        public static let `file kind` = Lint.Rule(.`file kind`) { source in
            let files =
                Lint.Rule.Scope.File.root(of: source).map { fileKindFiles(under: $0, relative: "") }
                ?? source.index.documents.sorted()
            let servers = fileKindServers(source)
            return files.compactMap { file -> Lint.Rule.Site? in
                guard !servers.contains(file), let path = Path::Path(checking: file), let kind = fileKindForbidden(path) else { return nil }
                return Lint.Rule.Site(
                    at: AbsolutePosition(utf8Offset: 0),
                    here: "`\(file)` is \(kind); write it in Swift, or move it into a `… Shims` target."
                )
            }
        }
    }

    private let fileKindScripts: Swift::Set<Swift::String> = ["sh", "bash", "zsh", "py", "jq", "rb", "pl", "js", "mjs", "ts"]
    private let fileKindC: Swift::Set<Swift::String> = ["c", "h", "cc", "cpp", "hpp", "m", "mm"]

    private func fileKindServers(_ source: borrowing Lint.Source.Parsed) -> Swift::Set<Swift::String> {
        var scripts: Swift::Set<Swift::String> = []
        for folder in source.index.packages where folder.split(separator: "/").last?.hasSuffix("-server") == true {
            scripts.insert(folder + "/release.sh")
        }
        if let name = Manifest.Graph(tree: source.tree).name, name.hasSuffix("-server") || name.hasSuffix("-host") {
            scripts.insert("release.sh")
        }
        return scripts
    }

    private func fileKindForbidden(_ path: Path::Path) -> Swift::String? {
        let components = path.portable.split(separator: "/").map(Swift::String.init)
        guard let name = components.last else { return nil }
        if components.contains(where: { $0.hasPrefix(".") }) { return nil }
        if name == "Makefile" || name == "GNUmakefile" { return "a Makefile" }
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return nil }
        let suffix = Swift::String(name[name.index(after: dot)...]).lowercased()
        if fileKindScripts.contains(suffix) { return "a script" }
        if fileKindC.contains(suffix), !components.dropLast().contains(where: { $0.hasSuffix("Shims") }),
            !components.contains("Tests")
        {
            return "C outside a `… Shims` target"
        }
        return nil
    }

    private func fileKindFiles(under root: Swift::String, relative: Swift::String) -> [Swift::String] {
        let folder = relative.isEmpty ? root : root + "/" + relative
        let directory: File.Directory
        do { directory = try File.Directory(validating: folder) } catch { return [] }
        var files: [Swift::String] = []
        for name in Lint.Rule.Scope.File.entries(in: directory) {
            let path = relative.isEmpty ? name : relative + "/" + name
            if Lint.Rule.Scope.File.isDirectory(root + "/" + path) {
                guard !Lint.Rule.Scope.File.skipped.contains(name), !name.hasPrefix(".") else { continue }
                files += fileKindFiles(under: root, relative: path)
            } else {
                files.append(path)
            }
        }
        return files
    }

    extension Lint.Rule {
        public static let `nested library package` = Lint.Rule(.`nested library package`) { source in
            let nested = source.index.packages.filter { !$0.split(separator: "/").contains("Tests") }.sorted()
            return nested.map { folder in
                Lint.Rule.Site(
                    at: AbsolutePosition(utf8Offset: 0),
                    here: "`\(folder)/Package.swift` is a second package; fold its targets into the library, move it under "
                        + "`Tests` as a fixture, or give it a repository of its own."
                )
            }
        }
    }

    extension Lint.Rule {
        public static let `repository name` = repositoryNameRule()

        public static let `repository name of a standards package` = repositoryNameRule(standards: true)

        public static let `repository name of a product` = repositoryNameRule(product: true)
    }

    private func repositoryNameRule(standards: Swift::Bool = false, product: Swift::Bool = false) -> Lint.Rule {
        let definition = Guidance.Rule<Lint.Place>.`repository name`(standards: standards, product: product)
        return Lint.Rule(
            definition,
            observe: { source, severity in
                Lint.Rule.observation(manifest: source, severity: severity, definition: definition) { graph in
                    guard Manifest.isRoot(path: source.path), let name = graph.name,
                        let position = graph.position, !name.contains(".")
                    else { return nil }
                    let words = name.lowercased().split(separator: "-").map(Swift::String.init)
                    var sites: [Lint.Rule.Site] = []
                    let own =
                        product || Rule.Repository.Name.publications.contains(name)
                        || standards && (words.count == 1 || standardNameHasPrimary(graph, named: name))
                    if !own, let last = Rule.Repository.Name.plural(name) {
                        sites.append(Lint.Rule.Site(at: position, case: "plural", ["name": name, "word": last]))
                    }
                    if let language = Rule.Repository.Name.language(name) {
                        sites.append(Lint.Rule.Site(at: position, case: "language", ["name": name, "language": language]))
                    }
                    return sites
                }
            }
        )
    }
#endif
