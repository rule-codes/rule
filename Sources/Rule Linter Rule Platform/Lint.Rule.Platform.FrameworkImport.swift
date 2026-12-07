public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    /// I2: an adapter over a platform framework is a target of its own, named for the adapter. A platform framework
    /// is imported only in a target whose name names it (`Picture AppKit`, `Sound AVFoundation`, `Capture Screen
    /// Capture`), so a package's primary target never imports one. Test targets are not judged. Not judged here: that
    /// the adapter target is conditional on the platform and holds no general logic.
    public static let `platform framework import` = Lint.Rule(
        id: "platform framework import",
        default: .warning,
        controls: [
            .init(
                id: "platform framework import in the primary target",
                source: "import AppKit\npublic struct Picture {}",
                path: "Sources/Picture/Picture.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "platform framework import in a target named for another role",
                source: "import AVFoundation\npublic struct Decoder {}",
                path: "Sources/Sound File/Decoder.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "platform framework import in its adapter target",
                source: "public import AppKit\nextension NSImage {}",
                path: "Sources/Picture AppKit/NSImage+Picture.swift",
                expectation: .clean
            ),
            .init(
                id: "platform framework import in an adapter named without kit",
                source: "import ScreenCaptureKit\npublic struct Stream {}",
                path: "Sources/Capture Screen Capture/Stream.swift",
                expectation: .clean
            ),
            .init(
                id: "platform framework import in a test target",
                source: "import AppKit",
                path: "Tests/Picture Tests/Picture Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "platform framework import outside a target",
                source: "import SwiftUI",
                path: "Hosts/App.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard !Lint.Scope.Target.isTest(source.path), let target = Lint.Scope.Target.name(of: source.path) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            var findings: [Diagnostic.Record] = []
            for statement in source.tree.statements {
                for node in platformFrameworkImports(statement.item) {
                    let module = node.path.first?.name.text ?? ""
                    guard platformFrameworks.contains(module), !platformFrameworkTarget(target, adapts: module) else {
                        continue
                    }
                    let location = source.converter.location(for: node.positionAfterSkippingLeadingTrivia)
                    findings.append(
                        Diagnostic.Record(
                            location: Source.Location(
                                fileID: source.file.name.id,
                                filePath: source.file.name.path,
                                line: Text.Line.Number(UInt(location.line)),
                                column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                            ),
                            severity: severity,
                            identifier: "platform framework import",
                            message: "[platform framework import] [I2]: a platform framework is imported only in the "
                                + "adapter target named for it. `\(target)` imports `\(module)`; move the code that "
                                + "needs it into a target of its own, such as `\(platformFrameworkOwner(target)) "
                                + "\(module)`, conditional on the platform."
                        )
                    )
                }
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

/// Apple's frameworks that only some platforms have: what an adapter target wraps.
internal let platformFrameworks: Swift::Set<Swift::String> = [
    "AppKit", "UIKit", "SwiftUI", "Cocoa", "WatchKit", "TVUIKit", "AVFoundation", "AVFAudio", "AVKit",
    "ScreenCaptureKit", "WebKit", "CloudKit", "Metal", "MetalKit", "Vision", "VisionKit", "Speech", "PhotosUI",
    "Photos", "PDFKit", "QuickLook", "StoreKit", "MapKit", "CoreLocation", "CoreMedia", "CoreVideo", "CoreImage",
    "CoreText", "QuartzCore", "Quartz", "ImageIO", "CoreGraphics", "RealityKit", "ARKit", "SceneKit", "SpriteKit",
    "GameController", "MediaPlayer", "Contacts", "EventKit", "UserNotifications", "AppIntents", "WidgetKit",
    "ActivityKit", "CoreBluetooth", "CoreMotion", "HealthKit", "HomeKit", "LocalAuthentication",
    "AuthenticationServices", "CoreSpotlight", "CoreML", "NaturalLanguage", "FoundationModels",
]

/// The `import` declarations of `item`, also inside `#if` clauses.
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

/// Whether `target`'s name names `framework`: a run of its words spells the framework, or the framework without
/// `Kit` or `Foundation` when that leaves at least three letters.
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

/// The name an adapter target of `target`'s package would start with: the target's first word.
private func platformFrameworkOwner(_ target: Swift::String) -> Swift::String {
    target.split(separator: " ").first.map(Swift::String.init) ?? target
}
