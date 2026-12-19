public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `compound type name` = Lint.Rule.`compound type name`(words: [])

    public static func `compound type name`(words: Swift::Set<Swift::String>) -> Lint.Rule {
        Lint.Rule(
            id: "compound type name",
            default: .warning,
            controls: [
                .init(
                    id: "compound type name local and coding keys",
                    source: "func f() { struct LocalRecord {} }\nstruct Value: Codable { enum CodingKeys: String, CodingKey { case a } }",
                    path: "Sources/Naming Core/Value.swift",
                    expectation: .clean
                ),
                .init(
                    id: "compound type name public compound",
                    source: "public struct FileDirectory {}",
                    path: "Sources/Naming Core/CompoundType.swift",
                    expectation: .findings(1)
                ),
                .init(
                    id: "compound type name top-level compound",
                    source: "public enum PortableDocumentFormat {}\npublic typealias PDF = PortableDocumentFormat",
                    path: "Sources/Portable Document Format/PortableDocumentFormat.swift",
                    expectation: .findings(1)
                ),
                .init(
                    id: "compound type name top-level raw identifier",
                    source: "public enum `Portable Document Format` {}\npublic typealias PDF = `Portable Document Format`",
                    path: "Sources/Portable Document Format/Portable Document Format.swift",
                    expectation: .clean
                ),
                .init(
                    id: "compound type name xunit brand",
                    source: "public struct XUnit {}",
                    path: "Sources/Naming Core/XUnit.swift",
                    expectation: .clean
                ),
                .init(
                    id: "compound type name single token",
                    source: "public struct Directory {}",
                    path: "Sources/Naming Core/SingleTokenType.swift",
                    expectation: .clean
                ),
                .init(
                    id: "compound type name spec namespace",
                    source: "public enum RFC_4122 {}",
                    path: "Sources/Naming Core/SpecNamespace.swift",
                    expectation: .clean
                ),
            ],
            observe: Lint.Rule.measured { source, severity in
                guard !namingIsPackageManifest(source.file.name.path) else { return [] }
                let visitor = NamingCompoundTypeVisitor(
                    source: source.file,
                    severity: severity,
                    converter: source.converter,
                    words: words
                )
                visitor.walk(source.tree)
                return visitor.matches
            }
        )
    }
}

private let namingCompoundTypeMessage: Swift::String =
    "[compound type name] [API-NAME-001]: types MUST use the `Nest.Name` "
    + "pattern. Compound type names like `FileDirectoryWalk` or "
    + "`DirectoryWalk` are forbidden — use the nested form "
    + "(`File.Directory.Walk`). Acronyms (`URL`, `UUID`, `IO`) are "
    + "permitted as single-word names; spec-namespace forms with "
    + "underscores (`RFC_4122`, `ISO_9945`) are exempt per "
    + "`[API-NAME-003]`. `package`-scope declarations and macro decls "
    + "are exempt; `fileprivate`/`private` type declarations including "
    + "members whose effective visibility is reduced by an enclosing "
    + "fileprivate/private type are exempt per "
    + "the API-NAME-002 private-surface-applicability note "
    + "(symmetric extension of the 2026-05-11 [API-NAME-002] amendment "
    + "— consumer-observable surface is the rule's intent and "
    + "fileprivate/private types have none even within the module). "
    + "Stdlib-method-mirror type names that elevate a Swift.Sequence "
    + "(or adjacent) method name to a namespace are exempt per "
    + "`[API-NAME-003]` — see `namingCompoundTypeStdlibMethodMirrorCitations` "
    + "in this rule's source for the citation set. Brand tokens whose "
    + "internal capitals are brand/spec orthography (`GitHub`, `OAuth`, "
    + "`IPv4`, …) are exempt per the #16 Option C ledger — see "
    + "`namingCompoundTypeBrandTokenCitations`; propose additions there "
    + "with the authority that fixes the spelling."

private let namingCompoundTypeTopLevelMessage: Swift::String =
    "[compound type name] [API-NAME-001]: a top-level type MUST NOT run words together. Write a spelled-out "
    + "compound name as a raw identifier with spaces, with its abbreviation as the typealias that code writes "
    + "(`public enum `Portable Document Format` {}` with `public typealias PDF = `Portable Document Format``), "
    + "or nest it (`File.Directory.Walk`). " + namingCompoundTypeMessage

private let namingCompoundTypeStdlibMethodMirrorCitations: [Swift::String: Swift::String] = [
    "CompactMap": "Swift.Sequence.compactMap(_:) / Swift.Optional.compactMap(_:)",
    "FlatMap": "Swift.Sequence.flatMap(_:) / Swift.Optional.flatMap(_:)",
    "ForEach": "Swift.Sequence.forEach(_:)",
    "AllSatisfy": "Swift.Sequence.allSatisfy(_:)",
]

private let namingCompoundTypeBrandTokenCitations: [Swift::String: Swift::String] = [
    "GitHub":
        "github.com brand orthography — ecosystem canonical `GitHub.Owner.ID` (github)",
    "OAuth": "RFC 6749 (The OAuth 2.0 Authorization Framework) — spec's own token spelling",
    "IPv4": "RFC 791 — protocol-version orthography (`IPv4.Address`, swift-rfc-791)",
    "IPv6": "RFC 8200 — protocol-version orthography",
    "PostgreSQL": "postgresql.org brand orthography",
    "SQLite": "sqlite.org brand orthography",
    "QStash": "upstash.com brand orthography — `QStash.Messages` (qstash)",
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
    "YouTube": "youtube.com brand orthography — `Google.YouTube.API` (google)",
    "CommonMark": "spec.commonmark.org (CommonMark Spec) — the specification's own name",
    "DocC": "swiftlang/swift-docc (Swift-DocC) — the tool's own name",
    "XUnit": "xUnit, the test-report format of `swift test --xunit-output` — the format's own name",
]

internal final class NamingCompoundTypeVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    let words: Swift::Set<Swift::String>
    var matches: [Diagnostic.Record] = []

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        words: Swift::Set<Swift::String>
    ) {
        self.source = source
        self.severity = severity
        self.converter = converter
        self.words = words
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        check(name: node.name, modifiers: node.modifiers, syntax: Syntax(node))
        return .visitChildren
    }
    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        if Naming.Visitor.extends(node.inheritanceClause) {
            return .visitChildren
        }
        check(name: node.name, modifiers: node.modifiers, syntax: Syntax(node))
        return .visitChildren
    }
    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        check(name: node.name, modifiers: node.modifiers, syntax: Syntax(node))
        return .visitChildren
    }
    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
        check(name: node.name, modifiers: node.modifiers, syntax: Syntax(node))
        return .visitChildren
    }
    override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
        check(name: node.name, modifiers: node.modifiers, syntax: Syntax(node))
        return .visitChildren
    }

    override func visit(_: MacroDeclSyntax) -> SyntaxVisitorContinueKind {
        .visitChildren
    }

    private func check(name token: TokenSyntax, modifiers: DeclModifierListSyntax, syntax: Syntax) {
        guard !hasPackageModifier(modifiers) else { return }
        if Naming.hasFileprivateOrPrivateEffective(syntax, modifiers: modifiers) {
            return
        }
        if Naming.isBackticked(token) { return }
        if token.text == "CodingKeys" || Self.isLocal(syntax) { return }
        let text = token.text
        guard isCompoundTypeIdentifier(text) else { return }
        let location = converter.location(for: token.positionAfterSkippingLeadingTrivia)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "compound type name",
                message: Self.isTopLevel(syntax) ? namingCompoundTypeTopLevelMessage : namingCompoundTypeMessage
            )
        )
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

    private static func isTopLevel(_ syntax: Syntax) -> Swift::Bool {
        var current = syntax.parent
        while let candidate = current {
            if candidate.is(MemberBlockSyntax.self) { return false }
            if candidate.is(SourceFileSyntax.self) { return true }
            current = candidate.parent
        }
        return false
    }

    private func hasPackageModifier(_ modifiers: DeclModifierListSyntax) -> Bool {
        for modifier in modifiers {
            if modifier.name.tokenKind == .keyword(.package) {
                return true
            }
        }
        return false
    }

    private func isCompoundTypeIdentifier(_ name: Swift::String) -> Bool {
        namingWordIsCompound(name, words: words)
    }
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
