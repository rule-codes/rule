#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `compound type name` = Lint.Rule.`compound type name`(words: [])

        public static func `compound type name`(words: Swift::Set<Swift::String>) -> Lint.Rule {
            Lint.Rule(.`compound type name`) { source in
                guard !Lint.Rule.Scope.File.isManifest(source.path) else { return [] }
                return Lint.Syntax.collect(DeclSyntax.self, in: source.tree).compactMap { declaration in
                    guard let name = NamingCompoundType.flaggedName(declaration, words: words) else { return nil }
                    guard NamingCompoundType.isTopLevel(Syntax(declaration)) else { return Lint.Rule.Site(name) }
                    return Lint.Rule.Site(name, case: "top level")
                }
            }
        }
    }

    private let namingCompoundTypeStdlibMethodMirrorCitations: [Swift::String: Swift::String] = [
        "CompactMap": "Swift.Sequence.compactMap(_:) / Swift.Optional.compactMap(_:)",
        "FlatMap": "Swift.Sequence.flatMap(_:) / Swift.Optional.flatMap(_:)",
        "ForEach": "Swift.Sequence.forEach(_:)",
        "AllSatisfy": "Swift.Sequence.allSatisfy(_:)",
    ]

    internal let namingCompoundTypeBrandTokenCitations: [Swift::String: Swift::String] = [
        "GitHub":
            "github.com brand orthography — ecosystem canonical `GitHub.Owner.ID` (github)",
        "OAuth": "RFC 6749 (The OAuth 2.0 Authorization Framework) — spec's own token spelling",
        "IPv4": "RFC 791 — protocol-version orthography (`IPv4.Address`, swift-rfc-791)",
        "IPv6": "RFC 8200 — protocol-version orthography",
        "PostgreSQL": "postgresql.org brand orthography",
        "SQLite": "sqlite.org brand orthography",
        "QStash": "upstash.com brand orthography — a product under `Upstash` (upstash)",
        "WordPress": "wordpress.org brand orthography — `WordPress.API` (wordpress)",
        "OpenAI": "openai.com brand orthography — `OpenAI.Chat.Completions` (openai-com-chat-completions)",
        "CloudKit": "Apple framework name (developer.apple.com/documentation/cloudkit)",
        "AppKit": "Apple framework or module name",
        "UIKit": "Apple framework or module name",
        "WebKit": "Apple framework or module name",
        "SwiftUI": "Apple framework or module name",
        "SwiftData": "Apple framework or module name",
        "CoreData": "Apple framework or module name",
        "CoreGraphics": "Apple framework or module name",
        "CoreText": "Apple framework or module name",
        "CoreImage": "Apple framework or module name",
        "CoreVideo": "Apple framework or module name",
        "CoreMedia": "Apple framework or module name",
        "CoreAudio": "Apple framework or module name",
        "CoreML": "Apple framework or module name",
        "CoreLocation": "Apple framework or module name",
        "CoreBluetooth": "Apple framework or module name",
        "CoreSpotlight": "Apple framework or module name",
        "CoreServices": "Apple framework or module name",
        "CoreFoundation": "Apple framework or module name",
        "MetalKit": "Apple framework or module name",
        "ScreenCaptureKit": "Apple framework or module name",
        "AVFoundation": "Apple framework or module name",
        "AVKit": "Apple framework or module name",
        "StoreKit": "Apple framework or module name",
        "MapKit": "Apple framework or module name",
        "PDFKit": "Apple framework or module name",
        "GameKit": "Apple framework or module name",
        "ARKit": "Apple framework or module name",
        "RealityKit": "Apple framework or module name",
        "WidgetKit": "Apple framework or module name",
        "HealthKit": "Apple framework or module name",
        "HomeKit": "Apple framework or module name",
        "SpriteKit": "Apple framework or module name",
        "SceneKit": "Apple framework or module name",
        "CryptoKit": "Apple framework or module name",
        "PhotosUI": "Apple framework or module name",
        "EventKit": "Apple framework or module name",
        "WatchKit": "Apple framework or module name",
        "AppIntents": "Apple framework or module name",
        "FoundationModels": "Apple framework or module name",
        "FoundationEssentials": "Apple framework or module name",
        "FoundationInternationalization": "Apple framework or module name",
        "WebAuthn": "W3C Web Authentication — the specification's own short name",
        "WebAssembly": "W3C WebAssembly — the specification's own name",
        "WebGPU": "W3C WebGPU — the specification's own name",
        "WebGL": "Khronos WebGL — the specification's own name",
        "WebRTC": "W3C WebRTC — the specification's own name",
        "WebSocket": "RFC 6455 (The WebSocket Protocol) — the specification's own spelling",
        "WebVTT": "W3C WebVTT — the specification's own name",
        "JavaScript": "the language's own name",
        "TypeScript": "the language's own name",
        "ECMAScript": "ECMA-262 — the specification's own name",
        "PostScript": "Adobe PostScript — the language's own name",
        "OpenType": "ISO/IEC 14496-22 OpenType — the format's own name",
        "TrueType": "Apple TrueType — the format's own name",
        "GraphQL": "GraphQL specification — the language's own name",
        "OpenAPI": "OpenAPI Specification — the specification's own name",
        "OpenID": "OpenID Foundation (openid.net) — the specifications' own spelling, `OpenID.Connect` (openid)",
        "SwiftLint": "realm/SwiftLint — the tool's own name",
        "SwiftPM": "Swift Package Manager — the tool's own short name",
        "SwiftSyntax": "swiftlang/swift-syntax — the module's own name",
        "MySQL": "mysql.com brand orthography",
        "MessagePack": "msgpack.org brand orthography — `MessagePack` (messagepack)",
        "LinkedIn": "linkedin.com brand orthography — `LinkedIn` (linkedin)",
        "OneSignal": "onesignal.com brand orthography — `OneSignal` (rule-interfaces/onesignal-api)",
        "YouTube": "youtube.com brand orthography — `Google.YouTube.API` (google)",
        "CommonMark": "spec.commonmark.org (CommonMark Spec) — the specification's own name",
        "DocC": "swiftlang/swift-docc (Swift-DocC) — the tool's own name",
        "XUnit": "xUnit, the test-report format of `swift test --xunit-output` — the format's own name",
    ]

    internal enum NamingCompoundType {
    }

    internal func namingWordIsCompound(_ name: Swift::String, words: Swift::Set<Swift::String>) -> Bool {
        if words.contains(name) {
            return false
        }
        if namingCompoundTypeStdlibMethodMirrorCitations[name] != nil {
            return false
        }
        if namingCompoundTypeBrandTokenCitations[name] != nil {
            return false
        }
        if name.contains("_") { return false }
        guard name.count >= 2 else { return false }
        let chars = Array(name)
        guard chars[0].isUppercase else { return false }
        var words = 1
        var i = 1
        while i < chars.count {
            let previous = chars[chars.index(before: i)]
            let curr = chars[i]
            let nextIndex = chars.index(after: i)
            let next: Swift::Character? = nextIndex < chars.endIndex ? chars[nextIndex] : nil
            if curr.isUppercase {
                if previous.isLowercase {
                    words += 1
                } else if previous.isUppercase, let next, next.isLowercase {
                    words += 1
                }
            }
            if words >= 2 { return true }
            i += 1
        }
        return false
    }

    package func spaced(_ name: Swift::String) -> Swift::String {
        guard namingWordIsCompound(name, words: []) else { return name }
        let chars = Array(name)
        var spaced = Swift::String(chars[0])
        for i in chars.indices.dropFirst() {
            let previous = chars[i - 1]
            let next: Swift::Character? = i + 1 < chars.endIndex ? chars[i + 1] : nil
            if chars[i].isUppercase, previous.isLowercase || (previous.isUppercase && next?.isLowercase == true) {
                spaced.append(" ")
            }
            spaced.append(chars[i])
        }
        return spaced
    }

    extension NamingCompoundType {
        static func flaggedName(_ declaration: DeclSyntax, words: Swift::Set<Swift::String>) -> TokenSyntax? {
            if let node = declaration.as(ClassDeclSyntax.self), Naming.Visitor.extends(node.inheritanceClause) { return nil }
            guard let named = Lint.Scope.Declaration.type(declaration) else { return nil }
            let syntax = Syntax(declaration)
            guard !named.modifiers.contains(where: { $0.name.tokenKind == .keyword(.package) }),
                !Naming.hasFileprivateOrPrivateEffective(syntax, modifiers: named.modifiers),
                !Naming.isBackticked(named.name),
                named.name.text != "CodingKeys",
                !isLocal(syntax),
                namingWordIsCompound(named.name.text, words: words)
            else { return nil }
            return named.name
        }

        private static func isLocal(_ syntax: Syntax) -> Swift::Bool {
            var current = syntax.parent
            while let candidate = current {
                if candidate.is(CodeBlockSyntax.self) || candidate.is(ClosureExprSyntax.self)
                    || candidate.is(AccessorBlockSyntax.self)
                {
                    return true
                }
                if candidate.is(MemberBlockSyntax.self) || candidate.is(SourceFileSyntax.self) { return false }
                current = candidate.parent
            }
            return false
        }

        static func isTopLevel(_ syntax: Syntax) -> Swift::Bool {
            var current = syntax.parent
            while let candidate = current {
                if candidate.is(MemberBlockSyntax.self) { return false }
                if candidate.is(SourceFileSyntax.self) { return true }
                current = candidate.parent
            }
            return false
        }
    }
#endif
