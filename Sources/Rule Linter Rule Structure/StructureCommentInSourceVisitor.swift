#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `comment in source` = Lint.Rule.`comment in source`(fork: false)

        public static let `comment in source in fork` = Lint.Rule.`comment in source`(fork: true)

        private static func `comment in source`(fork: Swift::Bool) -> Lint.Rule {
            Lint.Rule(
                .`comment in source`(fork: fork),
                default: .error,
                repair: { source in
                    let path = source.file.name.id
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
            ) { source in
                let path = source.file.name.id
                guard
                    path.hasPrefix("Sources/") || path.contains("/Sources/")
                        || path.hasPrefix("Tests/") || path.contains("/Tests/")
                else {
                    return []
                }
                let visitor = StructureCommentInSourceVisitor(
                    ceiling: structureCommentInSourceIsCounted(path),
                    verify: structureCommentInSourceIsTest(path),
                    header: fork
                )
                return visitor.matches(in: source.tree)
            }
        }
    }

    internal struct StructureCommentInSourceVisitor {
        let ceiling: Swift::Bool
        let verify: Swift::Bool
        let header: Swift::Bool

        init(ceiling: Swift::Bool, verify: Swift::Bool, header: Swift::Bool = false) {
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

        func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(TokenSyntax.self, in: tree).flatMap(records)
        }

        private func records(_ token: TokenSyntax) -> [Lint.Rule.Site] {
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
        ) -> [Lint.Rule.Site] {
            var matches: [Lint.Rule.Site] = []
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
                matches.append(Lint.Rule.Site(at: position))
            }
            return matches
        }
    }
#endif
