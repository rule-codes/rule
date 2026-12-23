#if Command
    internal import Lint
    internal import SwiftSyntax

    internal final class StructureCommentInSourceRewriter: SyntaxRewriter {
        let ceiling: Swift::Bool
        let verify: Swift::Bool
        let header: Swift::Bool

        init(ceiling: Swift::Bool, verify: Swift::Bool, header: Swift::Bool = false) {
            self.ceiling = ceiling
            self.verify = verify
            self.header = header
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ token: TokenSyntax) -> TokenSyntax {
            let leading =
                ceiling && structureCommentInSourceStartsCountedTest(token)
                ? structureCommentInSourceCeiling(token.leadingTrivia)
                : token.leadingTrivia
            let first = token.previousToken(viewMode: .sourceAccurate) == nil
            return
                token
                .with(
                    \.leadingTrivia,
                    stripped(
                        leading,
                        leading: true,
                        invariant: structureCommentInSourceOpensUnsafe(token),
                        header: header && first,
                        first: first
                    )
                )
                .with(
                    \.trailingTrivia,
                    stripped(token.trailingTrivia, leading: false, invariant: false, header: false, first: false)
                )
        }

        private func stripped(
            _ trivia: Trivia,
            leading: Swift::Bool,
            invariant: Swift::Bool,
            header: Swift::Bool,
            first: Swift::Bool
        ) -> Trivia {
            var pieces: [TriviaPiece] = []
            var skipNewline = false
            let admitted = structureCommentInSourceAdmittedIndices(trivia, invariant: invariant, ceiling: ceiling)
                .union(header ? structureCommentInSourceLicenceHeader(trivia) : [])
                .union(first ? structureCommentInSourceToolsVersion(trivia) : [])
            for (index, piece) in trivia.enumerated() {
                if skipNewline {
                    skipNewline = false
                    switch piece {
                    case .newlines(let count):
                        if count > 1 { pieces.append(.newlines(count - 1)) }
                        continue

                    case .carriageReturnLineFeeds(let count):
                        if count > 1 { pieces.append(.carriageReturnLineFeeds(count - 1)) }
                        continue

                    default:
                        break
                    }
                }
                guard structureCommentInSourceIsRemovable(piece, verify: verify), !admitted.contains(index) else {
                    pieces.append(piece)
                    continue
                }
                while let last = pieces.last, last.isSpaceOrTab {
                    pieces.removeLast()
                }
                skipNewline = leading && (pieces.last.map(\.isNewline) ?? true)
            }
            return Trivia(pieces: pieces)
        }
    }
#endif
