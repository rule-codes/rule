#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Naming
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `platform framework import` = Lint.Rule(.`platform framework import`) { source in
            guard let target = Lint.Scope.Target.name(of: source.path) else { return nil }
            var sites: [Lint.Rule.Site] = []
            for statement in source.tree.statements {
                for node in platformFrameworkImports(statement.item) {
                    let module = node.path.first?.name.text ?? ""
                    guard platformFrameworks.contains(module), !platformFrameworkTarget(target, adapts: module) else {
                        continue
                    }
                    sites.append(
                        Lint.Rule.Site(
                            node,
                            here: "`\(target)` imports `\(module)`; move the code that needs it into a target of its own, such as "
                                + "`\(platformFrameworkOwner(target)) \(spaced(module))`, conditional on the platform."
                        )
                    )
                }
            }
            return sites
        }
    }

    internal let platformFrameworks: Swift::Set<Swift::String> = [
        "AppKit", "UIKit", "SwiftUI", "Cocoa", "WatchKit", "TVUIKit", "AVFoundation", "AVFAudio", "AVKit",
        "ScreenCaptureKit", "WebKit", "CloudKit", "Metal", "MetalKit", "Vision", "VisionKit", "Speech", "PhotosUI",
        "Photos", "PDFKit", "QuickLook", "StoreKit", "MapKit", "CoreLocation", "CoreMedia", "CoreVideo", "CoreImage",
        "CoreText", "QuartzCore", "Quartz", "ImageIO", "CoreGraphics", "RealityKit", "ARKit", "SceneKit", "SpriteKit",
        "GameController", "MediaPlayer", "Contacts", "EventKit", "UserNotifications", "AppIntents", "WidgetKit",
        "ActivityKit", "CoreBluetooth", "CoreMotion", "HealthKit", "HomeKit", "LocalAuthentication",
        "AuthenticationServices", "CoreSpotlight", "CoreML", "NaturalLanguage", "FoundationModels",
    ]

    private func platformFrameworkImports(_ item: CodeBlockItemSyntax.Item) -> [ImportDeclSyntax] {
        if let node = item.as(ImportDeclSyntax.self) { return [node] }
        guard let conditional = item.as(IfConfigDeclSyntax.self) else { return [] }
        var imports: [ImportDeclSyntax] = []
        for clause in conditional.clauses {
            guard case .statements(let list)? = clause.elements else { continue }
            for statement in list { imports += platformFrameworkImports(statement.item) }
        }
        return imports
    }

    internal func platformFrameworkTarget(_ target: Swift::String, adapts framework: Swift::String) -> Swift::Bool {
        var stems = [framework]
        for suffix in ["Kit", "Foundation"] where framework.hasSuffix(suffix) && framework.count - suffix.count >= 3 {
            stems.append(Swift::String(framework.dropLast(suffix.count)))
        }
        let words = target.split(separator: " ").map(Swift::String.init)
        for start in words.indices {
            var run = ""
            for word in words[start...] {
                run += word
                if stems.contains(run) { return true }
            }
        }
        return false
    }

    private func platformFrameworkOwner(_ target: Swift::String) -> Swift::String {
        target.split(separator: " ").first.map(Swift::String.init) ?? target
    }
#endif
