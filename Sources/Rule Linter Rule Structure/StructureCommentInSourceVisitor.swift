public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `comment in source` = Lint.Rule.`comment in source`(fork: false)

    public static let `comment in source in fork` = Lint.Rule.`comment in source`(fork: true)

    private static func `comment in source`(fork: Swift::Bool) -> Lint.Rule {
        Lint.Rule(
            id: "comment in source",
            default: .error,
            controls: (fork ? structureCommentInSourceForkControls : []) + [
                .init(
                    id: "comment in source line",
                    source: "// Implementation note\nstruct Value {}",
                    path: "Sources/Structure Core/Value.swift",
                    expectation: .findings(1)
                ),
                .init(
                    id: "comment in source documentation",
                    source: "/// A value.\n/** A block. */\nstruct Value {}",
                    path: "Sources/Structure Core/Value.swift",
                    expectation: .findings(2)
                ),
                .init(
                    id: "comment in source disclosure markers",
                    source: "// SAFETY: Allocated once.\n// and never freed.\n"
                        + "// WHEN TO REMOVE: When the compiler lands it.\n// REMOVE-WHEN: Fixed upstream.\n"
                        + "// TRACKING: rule-codes/toolchain-issues#1\n// UNFROZEN: a registry that gains codes.\nstruct Value {}",
                    path: "Sources/Structure Core/Value.swift",
                    expectation: .clean
                ),
                .init(
                    id: "comment in source the invariant of nonisolated unsafe",
                    source: "// WHY: Written once, before any task starts.\nnonisolated(unsafe) var table: [Int] = []\n"
                        + "// Read on the main thread only.\n// SAFETY: the main thread writes it.\n"
                        + "nonisolated(unsafe) let cache = Cache()",
                    path: "Sources/Structure Core/Value.swift",
                    expectation: .clean
                ),
                .init(
                    id: "comment in source the standard of a declaration",
                    source: "// SOURCE: POSIX.1-2024, send, MSG_NOSIGNAL\npublic static let noSignal = 1",
                    path: "Sources/Structure Core/Value.swift",
                    expectation: .clean
                ),
                .init(
                    id: "comment in source why marker",
                    source: "// WHY: Routine narration.\nstruct Value {}",
                    path: "Sources/Structure Core/Value.swift",
                    expectation: .findings(1)
                ),
                .init(
                    id: "comment in source marker near miss",
                    source: "// Safety: lower case\n// SAFETY: ok\n\n// detached\n/* SAFETY: block */\nstruct Value {}",
                    path: "Sources/Structure Core/Value.swift",
                    expectation: .findings(3)
                ),
                .init(
                    id: "comment in source block and trailing",
                    source: "/* block */\nlet value = 1 // trailing",
                    path: "Sources/Structure Core/Value.swift",
                    expectation: .findings(2)
                ),
                .init(
                    id: "comment in source directive",
                    source: "// swift-linter:disable:next comment in source\nstruct Value {}",
                    path: "Sources/Structure Core/Value.swift",
                    expectation: .clean
                ),
                .init(
                    id: "comment in source engine directives",
                    source: "// swift-format-ignore: NeverUseForceTry\nlet value = try! load()\n"
                        + "// swiftlint:disable:next force_try\nlet other = try! load()\n"
                        + "// swift-format-ignore-file",
                    path: "Sources/Structure Core/Value.swift",
                    expectation: .clean
                ),
                .init(
                    id: "comment in source directive reason",
                    source: "func f() {\n    // swift-linter:disable:next do throws for typed catch\n    // REASON: Task.sleep throws untyped\n    try await Task.sleep(for: .seconds(1))\n}",
                    path: "Sources/Structure Core/Value.swift",
                    expectation: .clean
                ),
                .init(
                    id: "comment in source reason without directive",
                    source: "// REASON: no directive above\nstruct Value {}",
                    path: "Sources/Structure Core/Value.swift",
                    expectation: .findings(1)
                ),
                .init(
                    id: "comment in source reason after a blank line",
                    source: "// swift-linter:disable:next comment in source\n\n// REASON: detached\nstruct Value {}",
                    path: "Sources/Structure Core/Value.swift",
                    expectation: .findings(1)
                ),
                .init(
                    id: "comment in source linter tools version",
                    source: "// swift-linter-tools-version: 0.1\nimport Lint",
                    path: "Sources/Structure Core/Lint.swift",
                    expectation: .clean
                ),
                .init(
                    id: "comment in source linter tools version below the first line",
                    source: "import Lint\n// swift-linter-tools-version: 0.1\nlet value = 1",
                    path: "Sources/Structure Core/Lint.swift",
                    expectation: .findings(1)
                ),
                .init(
                    id: "comment in source string",
                    source: "let text = \"// not a comment\"",
                    path: "Sources/Structure Core/Value.swift",
                    expectation: .clean
                ),
                .init(
                    id: "comment in source ceiling of a counted call",
                    source: "extension Allocations {\n    // CEILING: The stream keeps the iterator in one object.\n"
                        + "    //   It is part of the stream the caller asks for.\n    @Test\n    func `count`() {}\n}",
                    path: "Tests/Allocations/Structure Core/Allocations+Value Tests.swift",
                    expectation: .clean
                ),
                .init(
                    id: "comment in source ceiling outside counted calls",
                    source: "// CEILING: Not a counted call.\nstruct Value {}",
                    path: "Tests/Structure Core Tests/Value Tests.swift",
                    expectation: .findings(1)
                ),
                .init(
                    id: "comment in source verify diagnostics in tests",
                    source: "// expected-error@+1 {{cannot convert}}\nlet invalid = Time.Coordinate.reference * 2\n"
                        + "let other = value + 1 // expected-warning {{unused}}\n"
                        + "//expected-note 2 {{declared here}}\nlet third = 3 // expected-remark{{remark}}",
                    path: "Tests/Typechecking/InvalidCoordinateScaling.swift",
                    expectation: .clean
                ),
                .init(
                    id: "comment in source verify diagnostics outside tests",
                    source: "// expected-error {{cannot convert}}\nstruct Value {}",
                    path: "Sources/Structure Core/Value.swift",
                    expectation: .findings(1)
                ),
                .init(
                    id: "comment in source verify near miss",
                    source: "// expected-errors are listed below\n// expected-error {{a}}\n// and its note\nstruct Value {}",
                    path: "Tests/Typechecking/Value.swift",
                    expectation: .findings(2)
                ),
                .init(
                    id: "comment in source test",
                    source: "// Test note\nstruct Value {}",
                    path: "Tests/Structure Core Tests/Value.swift",
                    expectation: .findings(1)
                ),
            ],
            observe: Lint.Rule.measured { source, severity in
                let path = source.file.name.path
                guard
                    path.hasPrefix("Sources/") || path.contains("/Sources/")
                        || path.hasPrefix("Tests/") || path.contains("/Tests/")
                else {
                    return []
                }
                let visitor = StructureCommentInSourceVisitor(
                    source: source.file,
                    severity: severity,
                    converter: source.converter,
                    ceiling: structureCommentInSourceIsCounted(path),
                    verify: structureCommentInSourceIsTest(path),
                    header: fork
                )
                return visitor.matches(in: source.tree)
            },
            repair: { source in
                let path = source.file.name.path
                guard
                    path.hasPrefix("Sources/") || path.contains("/Sources/")
                        || path.hasPrefix("Tests/") || path.contains("/Tests/")
                else {
                    return .unchanged
                }
                let original = source.tree.description
                let contents = StructureCommentInSourceRewriter(
                    ceiling: structureCommentInSourceIsCounted(path),
                    verify: structureCommentInSourceIsTest(path),
                    header: fork
                )
                .rewrite(Syntax(source.tree)).description
                return contents == original
                    ? .unchanged
                    : .edits([.rewrite(path: source.path, contents: contents)])
            }
        )
    }
}

private let structureCommentInSourceForkControls: [Lint.Rule.Control] = [
    .init(
        id: "comment in source in fork upstream licence header",
        source: "//===--- Value.swift ---===//\n//\n// Copyright (c) 2014 - 2020 Apple Inc. and the Swift project authors\n"
            + "// Licensed under Apache License v2.0 with Runtime Library Exception\n//\n//===---===//\n\n"
            + "// Changed by rule-forks: the value is stored directly.\n\nstruct Value {}",
        path: "Sources/Fork Core/Value.swift",
        expectation: .clean
    ),
    .init(
        id: "comment in source in fork mit header",
        source: "// Copyright (c) 2019 Sergej Jaskiewicz\n// SPDX-License-Identifier: MIT\n\nstruct Value {}",
        path: "Sources/Fork Core/Value.swift",
        expectation: .clean
    ),
    .init(
        id: "comment in source in fork leading narration",
        source: "// Value.swift\n// Created on 15.10.2019.\n\nstruct Value {}",
        path: "Sources/Fork Core/Value.swift",
        expectation: .findings(2)
    ),
    .init(
        id: "comment in source in fork header attached to the code",
        source: "// Copyright (c) 2019 Sergej Jaskiewicz\nstruct Value {}",
        path: "Sources/Fork Core/Value.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "comment in source in fork licence comment below the code",
        source: "struct Value {}\n\n// Copyright (c) 2019 Sergej Jaskiewicz\n\nstruct Other {}",
        path: "Sources/Fork Core/Value.swift",
        expectation: .findings(1)
    ),
]

@usableFromInline
internal let structureCommentInSourceMessage: Swift::String =
    "[comment in source] [SOURCE-NO-COMMENTS]: sources carry no comments (`//`, "
    + "`///`, `/* */`, `/** */`); names, types and tests carry the meaning. Admitted: "
    + "the disclosure lines the skills require (`// SAFETY:`, `// TRACKING:`, "
    + "`// WHEN TO REMOVE:`, `// REMOVE-WHEN:`, `// UNFROZEN:`, the reason a public "
    + "type stays unfrozen that census reads, and `// SOURCE: <document>, <section>`, the "
    + "standard a declaration follows, with their continuation lines), "
    + "`// swift-linter:` directives with their `// REASON:` line, and the "
    + "`// swift-format-ignore` and `// swiftlint:` directives the source gate's "
    + "other engines read, the `// swift-linter-tools-version:` header on the first line of a file, under Tests/ the `// expected-error`, `// expected-warning`, "
    + "`// expected-note` and `// expected-remark` lines the compiler's -verify mode "
    + "reads, and in a counted call under Tests/Allocations the "
    + "`// CEILING:` line that says why its count is what it is (`--fix` writes a "
    + "`///` comment of a counted test as one). This checks that a comment is one "
    + "of these, not that what it says is true. In a fork, the comments at the top of a file before its first blank line "
    + "are admitted when one of them names a copyright or a licence: the header a file from the upstream keeps, "
    + "and the notice that a changed file of an Apache 2.0 upstream carries."

internal struct StructureCommentInSourceVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    let ceiling: Swift::Bool
    let verify: Swift::Bool
    let header: Swift::Bool

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        ceiling: Swift::Bool,
        verify: Swift::Bool,
        header: Swift::Bool = false
    ) {
        self.source = source
        self.severity = severity
        self.converter = converter
        self.ceiling = ceiling
        self.verify = verify
        self.header = header
    }
}

internal let structureCommentInSourceMarkers: [Swift::String] = [
    "SAFETY:", "TRACKING:", "WHEN TO REMOVE:", "REMOVE-WHEN:", "UNFROZEN:", "SOURCE:",
]

internal let structureCommentInSourceDirectivePrefixes: [Swift::String] = [
    "// swift-linter:", "// swift-format-ignore", "// swiftlint:",
]

internal func structureCommentInSourceIsDirective(_ text: Swift::String) -> Swift::Bool {
    structureCommentInSourceDirectivePrefixes.contains { text.hasPrefix($0) }
}

internal let structureCommentInSourceVerifyKinds: [Swift::String] = [
    "expected-error", "expected-warning", "expected-note", "expected-remark",
]

internal func structureCommentInSourceIsVerify(_ text: Swift::String) -> Swift::Bool {
    guard text.hasPrefix("//"), !text.hasPrefix("///") else { return false }
    let body = text.dropFirst(2).drop { $0 == " " || $0 == "\t" }
    return structureCommentInSourceVerifyKinds.contains { kind in
        guard body.hasPrefix(kind) else { return false }
        guard let next = body.dropFirst(kind.count).first else { return false }
        return next == " " || next == "@" || next == "{" || next.isNumber
    }
}

internal func structureCommentInSourceIsTest(_ path: Swift::String) -> Swift::Bool {
    path.hasPrefix("Tests/") || path.contains("/Tests/")
}

internal let structureCommentInSourceCeilingMarker: Swift::String = "CEILING:"

internal func structureCommentInSourceIsMarker(_ text: Swift::String, ceiling: Swift::Bool) -> Swift::Bool {
    guard text.hasPrefix("//") else { return false }
    let body = text.dropFirst(2).drop { $0 == " " || $0 == "\t" }
    if ceiling, body.hasPrefix(structureCommentInSourceCeilingMarker) { return true }
    return structureCommentInSourceMarkers.contains { body.hasPrefix($0) }
}

internal func structureCommentInSourceIsCounted(_ path: Swift::String) -> Swift::Bool {
    path.hasPrefix("Tests/Allocations/") || path.contains("/Tests/Allocations/")
}

internal func structureCommentInSourceStartsCountedTest(_ token: TokenSyntax) -> Swift::Bool {
    var current = token.parent
    while let node = current {
        if let function = node.as(FunctionDeclSyntax.self) {
            return function.firstToken(viewMode: .sourceAccurate)?.id == token.id
                && function.attributes.contains { element in
                    element.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "Test"
                }
        }
        guard node.firstToken(viewMode: .sourceAccurate)?.id == token.id else { return false }
        current = node.parent
    }
    return false
}

internal func structureCommentInSourceCeiling(_ trivia: Trivia) -> Trivia {
    var pieces: [TriviaPiece] = []
    var opened = false
    for piece in trivia {
        guard case .docLineComment(let text) = piece else {
            pieces.append(piece)
            continue
        }
        let body = text.dropFirst(3).drop { $0 == " " }
        pieces.append(.lineComment(opened ? "//   \(body)" : "// \(structureCommentInSourceCeilingMarker) \(body)"))
        opened = true
    }
    return Trivia(pieces: pieces)
}

internal func structureCommentInSourceAdmittedIndices(
    _ trivia: Trivia,
    invariant: Swift::Bool = false,
    ceiling: Swift::Bool = false
) -> Swift::Set<Swift::Int> {
    let pieces = Array(trivia)
    var admitted: Swift::Set<Swift::Int> = invariant ? structureCommentInSourceInvariantBlock(pieces) : []
    for (index, piece) in pieces.enumerated() {
        switch piece {
        case .lineComment(let text):
            if structureCommentInSourceIsMarker(text, ceiling: ceiling) {
                admitted.insert(index)
                continue
            }
            guard let previous = structureCommentInSourcePreviousLine(pieces, before: index),
                case .lineComment(let prior) = pieces[previous]
            else { continue }
            if text.hasPrefix("// REASON:"), prior.hasPrefix("// swift-linter:disable:") {
                admitted.insert(index)
            } else if admitted.contains(previous), !structureCommentInSourceIsDirective(text) {
                admitted.insert(index)
            }

        default:
            continue
        }
    }
    return admitted
}

internal func structureCommentInSourcePreviousLine(
    _ pieces: [TriviaPiece],
    before index: Swift::Int
) -> Swift::Int? {
    var cursor = index - 1
    while cursor >= 0, structureCommentInSourceIsSpaceOrTab(pieces[cursor]) { cursor -= 1 }
    guard cursor >= 0 else { return nil }
    switch pieces[cursor] {
    case .newlines(1), .carriageReturnLineFeeds(1): cursor -= 1
    default: return nil
    }
    while cursor >= 0, structureCommentInSourceIsSpaceOrTab(pieces[cursor]) { cursor -= 1 }
    return cursor >= 0 ? cursor : nil
}

internal func structureCommentInSourceIsRemovable(_ piece: TriviaPiece, verify: Swift::Bool) -> Swift::Bool {
    switch piece {
    case .lineComment(let text):
        !structureCommentInSourceIsDirective(text) && !(verify && structureCommentInSourceIsVerify(text))

    case .docLineComment, .blockComment, .docBlockComment: true
    default: false
    }
}

private func structureCommentInSourceIsSpaceOrTab(_ piece: TriviaPiece) -> Swift::Bool {
    switch piece {
    case .spaces, .tabs: true
    default: false
    }
}

internal func structureCommentInSourceOpensUnsafe(_ token: TokenSyntax) -> Swift::Bool {
    var node = Syntax(token)
    while let parent = node.parent, parent.firstToken(viewMode: .sourceAccurate)?.id == token.id {
        node = parent
        let modifiers =
            node.as(VariableDeclSyntax.self)?.modifiers ?? node.as(FunctionDeclSyntax.self)?.modifiers
            ?? node.as(ClassDeclSyntax.self)?.modifiers ?? node.as(StructDeclSyntax.self)?.modifiers
        if let modifiers,
            modifiers.contains(where: { $0.name.tokenKind == .keyword(.nonisolated) && $0.detail?.detail.text == "unsafe" })
        {
            return true
        }
    }
    return false
}

internal func structureCommentInSourceInvariantBlock(_ pieces: [TriviaPiece]) -> Swift::Set<Swift::Int> {
    var block: Swift::Set<Swift::Int> = []
    var marked = false
    var cursor = pieces.endIndex - 1
    while cursor >= 0, structureCommentInSourceIsSpaceOrTab(pieces[cursor]) { cursor -= 1 }
    guard cursor >= 0 else { return [] }
    switch pieces[cursor] {
    case .newlines(1), .carriageReturnLineFeeds(1): cursor -= 1
    default: return []
    }
    while cursor >= 0 {
        while cursor >= 0, structureCommentInSourceIsSpaceOrTab(pieces[cursor]) { cursor -= 1 }
        guard cursor >= 0, case .lineComment(let text) = pieces[cursor] else { break }
        let body = text.dropFirst(2).drop { $0 == " " || $0 == "\t" }
        if body.hasPrefix("SAFETY:") || body.hasPrefix("WHY:") { marked = true }
        block.insert(cursor)
        cursor -= 1
        while cursor >= 0, structureCommentInSourceIsSpaceOrTab(pieces[cursor]) { cursor -= 1 }
        guard cursor >= 0 else { break }
        switch pieces[cursor] {
        case .newlines(1), .carriageReturnLineFeeds(1): cursor -= 1
        default: cursor = -1
        }
    }
    return marked ? block : []
}

internal let structureCommentInSourceToolsVersionPrefix: Swift::String = "// swift-linter-tools-version:"

internal func structureCommentInSourceToolsVersion(_ trivia: Trivia) -> Swift::Set<Swift::Int> {
    guard let piece = trivia.first, case .lineComment(let text) = piece,
        text.hasPrefix(structureCommentInSourceToolsVersionPrefix)
    else { return [] }
    return [0]
}

internal let structureCommentInSourceLicenceWords: [Swift::String] = ["copyright", "licence", "license", "spdx-license-identifier"]

internal func structureCommentInSourceLicenceHeader(_ trivia: Trivia) -> Swift::Set<Swift::Int> {
    let pieces = Array(trivia)
    let blank = pieces.lastIndex { piece in
        switch piece {
        case .newlines(let count), .carriageReturnLineFeeds(let count): count > 1
        default: false
        }
    }
    guard let blank else { return [] }
    var block: Swift::Set<Swift::Int> = []
    var licensed = false
    for (index, piece) in pieces[..<blank].enumerated() {
        let text: Swift::String? =
            switch piece {
            case .lineComment(let text), .docLineComment(let text), .blockComment(let text), .docBlockComment(let text): text
            default: nil
            }
        guard let text else { continue }
        block.insert(index)
        let lowered = text.lowercased()
        if structureCommentInSourceLicenceWords.contains(where: { lowered.contains($0) }) { licensed = true }
    }
    return licensed ? block : []
}

extension StructureCommentInSourceVisitor {

    func matches(in tree: some SyntaxProtocol) -> [Diagnostic.Record] {
        Lint.Syntax.collect(TokenSyntax.self, in: tree).flatMap(records)
    }

    private func records(_ token: TokenSyntax) -> [Diagnostic.Record] {
        let first = token.previousToken(viewMode: .sourceAccurate) == nil
        return scan(
            token.leadingTrivia,
            from: token.position,
            invariant: structureCommentInSourceOpensUnsafe(token),
            header: header && first,
            first: first
        ) + scan(token.trailingTrivia, from: token.endPositionBeforeTrailingTrivia, invariant: false, header: false, first: false)
    }

    private func scan(
        _ trivia: Trivia,
        from start: AbsolutePosition,
        invariant: Swift::Bool,
        header: Swift::Bool,
        first: Swift::Bool
    ) -> [Diagnostic.Record] {
        var matches: [Diagnostic.Record] = []
        var position = start
        let admitted = structureCommentInSourceAdmittedIndices(trivia, invariant: invariant, ceiling: ceiling)
            .union(header ? structureCommentInSourceLicenceHeader(trivia) : [])
            .union(first ? structureCommentInSourceToolsVersion(trivia) : [])
        for (index, piece) in trivia.enumerated() {
            defer { position = position.advanced(by: piece.sourceLength.utf8Length) }
            guard !admitted.contains(index) else { continue }
            let text: Swift::String? =
                switch piece {
                case .lineComment(let text): text
                case .docLineComment(let text), .blockComment(let text), .docBlockComment(let text): text
                default: nil
                }
            guard let text, !structureCommentInSourceIsDirective(text),
                !(verify && structureCommentInSourceIsVerify(text))
            else { continue }
            let location = converter.location(for: position)
            matches.append(
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.name.id,
                        filePath: source.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "comment in source",
                    message: structureCommentInSourceMessage
                )
            )
        }
        return matches
    }
}
