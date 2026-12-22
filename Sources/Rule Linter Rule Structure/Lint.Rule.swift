internal import Cardinal
internal import File_System
public import Lint
internal import Lint_Rule_Structure
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `file name nested path` = Lint.Rule(
        id: "file name nested path",
        default: .warning,
        controls: [
            .init(
                id: "file name nested path backticked name",
                source: "extension Lint.Rule { struct `Path Grammar` {} }",
                path: "Sources/Structure Core/Lint.Rule.Path Grammar.swift",
                expectation: .clean
            ),
            .init(
                id: "file name nested path hoisted type",
                source: "struct __ParserError {}",
                path: "Sources/Structure Core/Parser.Error.swift",
                expectation: .clean
            ),
            .init(
                id: "file name nested path upstream licensed package",
                source: "enum Array { struct Dynamic {} }",
                path: "Sources/Structure Core/Array.swift",
                expectation: .clean,
                license: .text("MIT License\n\nCopyright (c) 2025 Point-Free, Inc.\n\nPermission is hereby granted")
            ),
            .init(
                id: "file name nested path own module selector",
                source: "extension Cyclic::Cyclic.Group { public struct Modulus { public let value: Int } }",
                path: "Sources/Cyclic/Cyclic.Group.Modulus.swift",
                expectation: .clean
            ),
            .init(
                id: "file name nested path stdlib module selector",
                source: "extension Swift::String { public struct Coder { public let value: Int } }",
                path: "Sources/Coder/Swift.String.Coder.swift",
                expectation: .clean
            ),
            .init(
                id: "file name nested path mismatched basename",
                source: "enum Array { struct Dynamic {} }",
                path: "Sources/Structure Core/Array.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "file name nested path matching basename",
                source: "enum Array { struct Dynamic {} }",
                path: "Sources/Structure Core/Array.Dynamic.swift",
                expectation: .clean
            ),
            .init(
                id: "file name nested path fuller path",
                source: "extension DateTime { public struct Error {} }",
                path: "Sources/Calendar Gregorian/Gregorian.DateTime.Error.swift",
                expectation: .clean
            ),
            .init(
                id: "file name nested path test scope",
                source: "enum Array { struct Dynamic {} }",
                path: "Tests/Structure Tests/Array.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if Manifest.isUpstream(source.index.license) { return [] }
            let path = source.file.name.path
            guard path.hasPrefix("Sources/") || path.contains("/Sources/") else {
                return []
            }
            for excluded in ["Tests", "Experiments", "Examples"] {
                if path == excluded
                    || path.hasPrefix("\(excluded)/")
                    || path.contains("/\(excluded)/")
                {
                    return []
                }
            }
            if structureIsEntryPointFile(source) { return [] }
            guard let slashIndex = path.lastIndex(of: "/") else {
                return structureFileNameNestedPathFindings(
                    basename: path,
                    source: source.file,
                    severity: severity,
                    converter: source.converter,
                    tree: source.tree
                )
            }
            let filename = Swift::String(path[path.index(after: slashIndex)...])
            return structureFileNameNestedPathFindings(
                basename: filename,
                source: source.file,
                severity: severity,
                converter: source.converter,
                tree: source.tree
            )
        },
        repair: { source in
            let path = source.path.underlying
            let filename = path.split(separator: "/").last.map(Swift::String.init) ?? path
            if structureIsEntryPointFile(source) { return .unchanged }
            guard let mismatch = structureFileNameNestedPathMismatch(basename: filename, tree: source.tree) else {
                return .unchanged
            }
            guard structurePathNamesFile(mismatch.dottedPath) else { return .unchanged }
            return structureRename(source, to: mismatch.dottedPath)
        }
    )
}

private func structureFileNameNestedPathFindings(
    basename filename: Swift::String,
    source: Source.File,
    severity: Diagnostic.Severity,
    converter: SourceLocationConverter,
    tree: SourceFileSyntax
) -> [Diagnostic.Record] {
    guard let mismatch = structureFileNameNestedPathMismatch(basename: filename, tree: tree) else { return [] }
    let location = converter.location(for: mismatch.position)
    return [
        Diagnostic.Record(
            location: Source.Location(
                fileID: source.name.id,
                filePath: source.name.path,
                line: Text.Line.Number(UInt(location.line)),
                column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
            ),
            severity: severity,
            identifier: "file name nested path",
            message: structureFileNameNestedPathMessage(
                basename: Swift::String(filename.dropLast(".swift".count)),
                dottedPath: mismatch.dottedPath
            )
        )
    ]
}

internal func structureFileNameNestedPathMismatch(
    basename filename: Swift::String,
    tree: SourceFileSyntax
) -> (dottedPath: Swift::String, position: AbsolutePosition)? {
    guard filename.hasSuffix(".swift") else { return nil }
    let basename = Swift::String(filename.dropLast(".swift".count))

    if basename.contains("+") || basename.contains(" where ") { return nil }

    let collector = Collector(tree)

    guard collector.primaryTypes.count == 1 else { return nil }
    let primary = collector.primaryTypes[0]

    let resolvedOwnPath = structureFileNameNestedPathResolve(primary.node)
    var dottedPath =
        primary.extensionPrefix.isEmpty
        ? resolvedOwnPath
        : "\(primary.extensionPrefix).\(resolvedOwnPath)"

    if let protocolDecl = primary.node.as(ProtocolDeclSyntax.self) {
        let protocolName = protocolDecl.name.text
        for extensionDecl in collector.topLevelExtensions {
            guard
                let carrierPath = structureDottedName(
                    of: extensionDecl.extendedType
                )
            else { continue }
            for member in extensionDecl.memberBlock.members {
                guard let alias = member.decl.as(TypeAliasDeclSyntax.self) else { continue }
                guard Lint.Syntax.Identifier.unescaped(alias.name.text) == "Protocol" else {
                    continue
                }
                guard
                    let aliasedName = structureDottedName(of: alias.initializer.value)
                else { continue }
                guard aliasedName == protocolName else { continue }
                dottedPath = "\(carrierPath).Protocol"
            }
        }
    }

    dottedPath = Swift::String(dottedPath.filter { $0 != "`" })
    guard basename != dottedPath else { return nil }
    if basename.hasSuffix(".\(dottedPath)") { return nil }
    if dottedPath.split(separator: ".").contains(where: { $0.hasPrefix("__") }) { return nil }

    let wrappingPosition = primary.wrappingExtension?.position
    let others = collector.topLevelExtensions.filter { $0.position != wrappingPosition }
    if !others.isEmpty {
        let allDiscriminated = others.allSatisfy { extensionDecl in
            let hasConformance =
                extensionDecl.inheritanceClause.map { !$0.inheritedTypes.isEmpty } ?? false
            let hasWhere = extensionDecl.genericWhereClause != nil
            let staysWithType =
                !hasWhere && structureIsStdlibOnlyConformanceExtension(extensionDecl)
            return (hasConformance || hasWhere) && !staysWithType
        }
        if allDiscriminated { return nil }
    }

    return (dottedPath, primary.namePosition)
}

@usableFromInline
internal func structureFileNameNestedPathMessage(
    basename: Swift::String,
    dottedPath: Swift::String
) -> Swift::String {
    "[file name nested path] [API-IMPL-006]: file name '\(basename).swift' does not match "
        + "the declared type's nested path '\(dottedPath)'; rename to '\(dottedPath).swift'"
}

private func structureFileNameNestedPathResolve(_ node: DeclSyntax) -> Swift::String {
    guard let enumDecl = node.as(EnumDeclSyntax.self) else {
        return structureFileNameNestedPathOwnName(node) ?? ""
    }
    var nestedTypes: [DeclSyntax] = []
    for member in enumDecl.memberBlock.members {
        if member.decl.is(EnumCaseDeclSyntax.self) {
            return enumDecl.name.text
        }
        if member.decl.is(TypeAliasDeclSyntax.self) { continue }
        if structureFileNameNestedPathIsPrimaryTypeDecl(member.decl) {
            nestedTypes.append(member.decl)
            continue
        }
        return enumDecl.name.text
    }
    guard nestedTypes.count == 1 else {
        return enumDecl.name.text
    }
    return "\(enumDecl.name.text).\(structureFileNameNestedPathResolve(nestedTypes[0]))"
}

private func structureFileNameNestedPathIsPrimaryTypeDecl(_ declaration: DeclSyntax) -> Swift::Bool {
    declaration.is(StructDeclSyntax.self)
        || declaration.is(ClassDeclSyntax.self)
        || declaration.is(EnumDeclSyntax.self)
        || declaration.is(ActorDeclSyntax.self)
        || declaration.is(ProtocolDeclSyntax.self)
}

private func structureFileNameNestedPathOwnName(_ node: DeclSyntax) -> Swift::String? {
    if let d = node.as(StructDeclSyntax.self) { return d.name.text }
    if let d = node.as(ClassDeclSyntax.self) { return d.name.text }
    if let d = node.as(ActorDeclSyntax.self) { return d.name.text }
    if let d = node.as(ProtocolDeclSyntax.self) { return d.name.text }
    if let d = node.as(EnumDeclSyntax.self) { return d.name.text }
    return nil
}

internal func isPrimary(_ decl: DeclSyntax) -> Swift::Bool {
    if let classDecl = decl.as(ClassDeclSyntax.self) {
        if structureExtendsVisitorFamily(classDecl.inheritanceClause) { return false }
        return true
    }
    return decl.is(StructDeclSyntax.self)
        || decl.is(EnumDeclSyntax.self)
        || decl.is(ActorDeclSyntax.self)
        || decl.is(ProtocolDeclSyntax.self)
}

internal func position(of node: DeclSyntax) -> AbsolutePosition {
    if let d = node.as(StructDeclSyntax.self) { return d.name.positionAfterSkippingLeadingTrivia }
    if let d = node.as(ClassDeclSyntax.self) { return d.name.positionAfterSkippingLeadingTrivia }
    if let d = node.as(EnumDeclSyntax.self) { return d.name.positionAfterSkippingLeadingTrivia }
    if let d = node.as(ActorDeclSyntax.self) { return d.name.positionAfterSkippingLeadingTrivia }
    if let d = node.as(ProtocolDeclSyntax.self) { return d.name.positionAfterSkippingLeadingTrivia }
    return node.positionAfterSkippingLeadingTrivia
}

extension Lint.Rule {

    public static let `forbidden license header` = Lint.Rule(
        id: "forbidden license header",
        default: .error,
        controls: [
            .init(
                id: "forbidden license header complete",
                source: "// Copyright (c) 2026 Example\n"
                    + "// Licensed under Apache License v2.0\n\nstruct Value {}",
                path: "Sources/Structure Core/Value.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "forbidden license header ordinary comment",
                source: "// Implementation note\nstruct Value {}",
                path: "Sources/Structure Core/Value.swift",
                expectation: .clean
            ),
            .init(
                id: "forbidden license header partial",
                source: "// Licensed under Apache License v2.0\nstruct Value {}",
                path: "Sources/Structure Core/Value.swift",
                expectation: .findings(1)
            ),
        ],
        observe: { source, severity in
            let recognition = Lint.License.Header.recognize(in: source.tree.description)
            switch recognition {
            case .absent:
                return Lint.Rule.Observation(findings: [], coverage: .measured)

            case .complete(let header):
                return Lint.Rule.Observation(
                    findings: [
                        forbiddenLicenseHeaderFinding(
                            source: source,
                            severity: severity,
                            line: Swift::Int(clamping: header.start) + 1
                        )
                    ],
                    coverage: .measured
                )

            case .refused(let refusal):
                return Lint.Rule.Observation(
                    findings: [
                        forbiddenLicenseHeaderFinding(
                            source: source,
                            severity: severity,
                            detail: "ambiguous leading license block: \(refusal)"
                        )
                    ],
                    coverage: .measured
                )
            }
        },
        repair: { source in
            switch Lint.License.Header.recognize(in: source.tree.description) {
            case .absent:
                .unchanged

            case .complete(let header):
                if let contents = header.removing(from: source.tree.description) {
                    .edits([.rewrite(path: source.path, contents: contents)])
                } else {
                    .refused(.ambiguousRepair("recognized header could not be removed"))
                }

            case .refused(let refusal):
                .refused(.ambiguousRepair("ambiguous leading license block: \(refusal)"))
            }
        }
    )
}

private func forbiddenLicenseHeaderFinding(
    source: borrowing Lint.Source.Parsed,
    severity: Diagnostic.Severity,
    line: Swift::Int = 1,
    detail: Swift::String = "remove the complete leading license block"
) -> Diagnostic.Record {
    Diagnostic.Record(
        location: Source.Location(fileID: source.file.name.id, filePath: source.file.name.path, line: Text.Line.Number(UInt(line)), column: Text.Line.Column(_unchecked: Cardinal(UInt(1)))),
        severity: severity,
        identifier: "forbidden license header",
        message: "[forbidden license header]: Rule Swift source headers are forbidden; \(detail)"
    )
}

extension Lint.Rule {

    public static let `suppression reason required` = Lint.Rule(
        id: "suppression reason required",
        default: .error,
        controls: [
            .init(
                id: "suppression reason required missing reason",
                source: """
                    // swift-linter:disable:next malformed suppression directive
                    let value = compute()
                    """,
                path: "Controls/SuppressionReasonRequired.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "suppression reason required reason given",
                source: """
                    // swift-linter:disable:next malformed suppression directive
                    // REASON: the directive below is the subject of this file.
                    let value = compute()
                    """,
                path: "Controls/SuppressionReasonGiven.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            reasonless(
                tree: source.tree,
                file: source.file,
                converter: source.converter,
                severity: severity
            )
        }
    )
}

@usableFromInline
internal let `suppression reason required message`: Swift::String =
    "[suppression reason required] [LINT-SUPPRESS-002]: every "
    + "`swift-linter:disable:next` or `swift-linter:disable:line` directive "
    + "must have an immediately associated `// REASON:` continuation with "
    + "non-whitespace prose."

private let suppressionReasonRequiredPrefixes = [
    "// swift-linter:disable:next ",
    "// swift-linter:disable:line ",
]

internal func reasonless(
    tree: SourceFileSyntax,
    file: Source.File,
    converter: SourceLocationConverter,
    severity: Diagnostic.Severity
) -> [Diagnostic.Record] {
    var comments: [(text: Swift::String, position: AbsolutePosition, line: Swift::Int)] = []

    for token in tree.tokens(viewMode: .sourceAccurate) {
        suppressionReasonRequiredCollect(
            token.leadingTrivia,
            tokenStartPosition: token.position,
            converter: converter,
            into: &comments
        )
        suppressionReasonRequiredCollect(
            token.trailingTrivia,
            tokenStartPosition: token.endPositionBeforeTrailingTrivia,
            converter: converter,
            into: &comments
        )
    }

    var findings: [Diagnostic.Record] = []
    let lines = tree.description.split(separator: "\n", omittingEmptySubsequences: false)

    for comment in comments
    where suppressionReasonRequiredPrefixes.contains(where: comment.text.hasPrefix) {
        guard let prefix = suppressionReasonRequiredPrefixes.first(where: comment.text.hasPrefix),
            comment.text.dropFirst(prefix.count).contains(where: { !$0.isWhitespace })
        else { continue }

        guard comment.line < lines.count else {
            findings.append(
                suppressionReasonRequiredFinding(
                    for: comment,
                    file: file,
                    converter: converter,
                    severity: severity
                )
            )
            continue
        }

        let continuation = lines[comment.line].drop(while: { $0 == " " || $0 == "\t" })
        let reasonPrefix = "// REASON:"
        guard continuation.hasPrefix(reasonPrefix),
            continuation.dropFirst(reasonPrefix.count).contains(where: { !$0.isWhitespace })
        else {
            findings.append(
                suppressionReasonRequiredFinding(
                    for: comment,
                    file: file,
                    converter: converter,
                    severity: severity
                )
            )
            continue
        }
    }
    return findings
}

private func suppressionReasonRequiredCollect(
    _ trivia: Trivia,
    tokenStartPosition: AbsolutePosition,
    converter: SourceLocationConverter,
    into comments: inout [(text: Swift::String, position: AbsolutePosition, line: Swift::Int)]
) {
    var cursor = tokenStartPosition
    for piece in trivia {
        let position = cursor
        defer { cursor = cursor.advanced(by: piece.sourceLength.utf8Length) }
        guard case .lineComment(let text) = piece else { continue }
        comments.append(
            (text, position, converter.location(for: position).line)
        )
    }
}

private func suppressionReasonRequiredFinding(
    for comment: (text: Swift::String, position: AbsolutePosition, line: Swift::Int),
    file: Source.File,
    converter: SourceLocationConverter,
    severity: Diagnostic.Severity
) -> Diagnostic.Record {
    let location = converter.location(for: comment.position)
    return Diagnostic.Record(
        location: Source.Location(
            fileID: file.name.id,
            filePath: file.name.path,
            line: Text.Line.Number(UInt(location.line)),
            column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
        ),
        severity: severity,
        identifier: "suppression reason required",
        message: `suppression reason required message`
    )
}

extension Lint.Rule {
    public static let `windows path name` = Lint.Rule(
        id: "windows path name",
        default: .error,
        controls: [
            .init(
                id: "windows path name ordinary",
                source: "struct Value {}",
                path: "Sources/Structure Core/Value.swift",
                expectation: .clean
            ),
            .init(
                id: "windows path name colon",
                source: "extension Array where Element: Comparable {}",
                path: "Sources/Structure Core/Array where Element: Comparable.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "windows path name device",
                source: "struct Value {}",
                path: "Tests/Structure Tests/aux.swift",
                expectation: .findings(1)
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let path = source.file.name.path
            guard let refusal = windowsPathNameRefusal(path) else { return [] }
            return [
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: path,
                        line: Text.Line.Number(UInt(1)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(1)))
                    ),
                    severity: severity,
                    identifier: "windows path name",
                    message: "`\(path)` cannot be checked out by Git on Windows: \(refusal); rename it."
                )
            ]
        }
    )
}

internal func windowsPathNameRefusal(_ path: Swift::String) -> Swift::String? {
    let components = path.split(separator: "/", omittingEmptySubsequences: true)
    guard let root = components.firstIndex(where: { $0 == "Sources" || $0 == "Tests" }) else { return nil }
    for component in components[root...] {
        if let refusal = windowsComponentRefusal(component) { return refusal }
    }
    return nil
}

private func windowsComponentRefusal(_ component: Swift::Substring) -> Swift::String? {
    if let character = component.first(where: { "<>:\"|?*".contains($0) }) {
        return "`\(component)` has `\(character)`"
    }
    if component.hasSuffix(" ") { return "`\(component)` ends in a space" }
    if component.hasSuffix(".") { return "`\(component)` ends in a dot" }
    let stem = component.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)[0].uppercased()
    if windowsDeviceNames.contains(stem) {
        return "`\(component)` is the reserved device name \(stem)"
    }
    return nil
}

private let windowsDeviceNames: Swift::Set<Swift::String> = Swift::Set(
    ["CON", "PRN", "AUX", "NUL"] + (1...9).flatMap { ["COM\($0)", "LPT\($0)"] }
)

extension Lint.Rule {
    public static let `empty source file` = Lint.Rule(
        id: "empty source file",
        default: .error,
        controls: [
            .init(
                id: "empty source file nothing",
                source: "",
                path: "Sources/Structure Core/exports.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "empty source file blank lines",
                source: "\n\n  \n",
                path: "Tests/Structure Core Tests/Value Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "empty source file import",
                source: "public import Lint\n",
                path: "Sources/Structure Core/exports.swift",
                expectation: .clean
            ),
            .init(
                id: "empty source file empty extension",
                source: "extension Value {}\n",
                path: "Sources/Structure Core/Value.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard structureEmptySourceFileApplies(source.file.name.path), structureIsEmptySource(source.tree) else {
                return []
            }
            return [
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(1),
                        column: Text.Line.Column(_unchecked: Cardinal.one)
                    ),
                    severity: severity,
                    identifier: "empty source file",
                    message: structureEmptySourceFileMessage
                )
            ]
        },
        repair: { source in
            guard structureEmptySourceFileApplies(source.file.name.path), structureIsEmptySource(source.tree),
                structureEmptySourceFileDeletable(source)
            else {
                return .unchanged
            }
            return .edits([.delete(path: source.path)])
        }
    )
}

@usableFromInline
internal let structureEmptySourceFileMessage: Swift::String =
    "[empty source file]: a Swift file holds code. A file with nothing but white space is deleted "
    + "(`rule codes lint --fix` does, unless it is the only source of its target or the manifest names it)."

internal func structureEmptySourceFileDeletable(_ source: borrowing Lint.Source.Parsed) -> Swift::Bool {
    let own = source.path.underlying
    let parts = own.split(separator: "/")
    guard parts.count > 2, let filename = parts.last else { return false }
    let target = parts.prefix(2)
    let siblings = source.index.imports.keys.contains { other in
        other.underlying != own && other.underlying.split(separator: "/").prefix(2).elementsEqual(target)
    }
    guard siblings else { return false }
    let absolute = source.file.name.path
    guard absolute.hasSuffix(own) else { return false }
    let root = Swift::String(absolute.dropLast(own.count))
    let file: File.Path
    do throws(File.Path.Error) { file = try File.Path(root + "Package.swift") } catch { return false }
    guard let manifest = structureFileText(at: file) else { return false }
    return !(manifest.contains("sources:") && manifest.contains(Swift::String(filename)))
}

internal func structureEmptySourceFileApplies(_ path: Swift::String) -> Swift::Bool {
    path.hasSuffix(".swift")
        && (path.hasPrefix("Sources/") || path.contains("/Sources/")
            || path.hasPrefix("Tests/") || path.contains("/Tests/"))
}

internal func structureIsEmptySource(_ tree: SourceFileSyntax) -> Swift::Bool {
    tree.statements.isEmpty
        && tree.endOfFileToken.leadingTrivia.allSatisfy { piece in
            switch piece {
            case .spaces, .tabs, .newlines, .carriageReturns, .carriageReturnLineFeeds, .formfeeds, .verticalTabs:
                true

            default:
                false
            }
        }
}
