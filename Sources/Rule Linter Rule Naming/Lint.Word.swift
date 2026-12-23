#if Command
    public import Lint_Place
    internal import SwiftSyntax

    extension Lint {
        public struct Word: Sendable, Equatable {
            public let meaning: Swift::String
            public let word: Swift::String
            public let members: [Swift::String]
            public let labels: [Swift::String]
            public let cases: [Swift::String]
            public let types: [Swift::String]

            public init(
                meaning: Swift::String,
                word: Swift::String,
                members: [Swift::String] = [],
                labels: [Swift::String] = [],
                cases: [Swift::String] = [],
                types: [Swift::String] = []
            ) {
                self.meaning = meaning
                self.word = word
                self.members = members
                self.labels = labels
                self.cases = cases
                self.types = types
            }
        }
    }

    extension Lint.Word {
        public static let fleet: [Lint.Word] = [
            .init(
                meaning: "Make shared storage unique before a write",
                word: "`unshare()`",
                members: ["makeUnique", "ensureUnique", "makeUniquelyReferenced", "ensureUniquelyReferenced"]
            ),
            .init(
                meaning: "Make room for elements",
                word: "`reserve(minimum:)`, `reserve(additional:)`",
                members: ["reserveCapacity"]
            ),
            .init(meaning: "Bounds of a count", word: "`minimum:`, `maximum:`", labels: ["min", "max", "atLeast", "atMost"]),
            .init(
                meaning: "Remove every element",
                word: "`removeAll`, with `capacity: .kept` or `.released` (type `Retention`); `clear` means a bit set to zero",
                labels: ["keepingCapacity"]
            ),
            .init(
                meaning: "An end of a two-ended container",
                word: "a `Position` argument, `.front` or `.back`: `push(_:to:)`, `pop(from:)`, `peek(at:)`, `insert(_:at:)`",
                members: [
                    "pushFront", "pushBack", "popFront", "popBack", "peekFront", "peekBack", "insertFront", "insertBack",
                    "removeFront", "removeBack", "appendFront", "prependBack",
                ]
            ),
            .init(meaning: "Look at an element without removing or copying it", word: "`peek`", members: ["inspect", "glance"]),
            .init(meaning: "A yes-or-no parameter", word: "an enum with past-participle cases, never `Bool`", types: ["Bool"]),
            .init(
                meaning: "Change the thrown type of a parser, serializer or coder",
                word: "`failure(map:)`",
                members: ["mapError"]
            ),
            .init(
                meaning: "Upper or lower case",
                word: "`case:` with `.upper`, `.lower`",
                labels: ["uppercase", "lowercase", "uppercased", "lowercased"],
                cases: ["uppercase", "lowercase", "uppercased", "lowercased"]
            ),
            .init(
                meaning: "Whitespace of serialized text",
                word: "`Layout` with `.compacted`, `.indented`",
                labels: ["pretty", "prettyPrinted", "prettyPrint", "compact"],
                cases: ["pretty", "prettyPrinted", "compact", "minified"]
            ),
            .init(
                meaning: "What may happen; a verdict",
                word: "`.allowed` or `.forbidden`; `.accepted` or `.rejected`",
                cases: ["allow", "deny", "denied", "permitted", "accept", "reject"]
            ),
            .init(
                meaning: "What to do when the object exists",
                word: "`existing:`",
                labels: ["ifExists", "whenExists", "onExisting", "onConflict"]
            ),
            .init(
                meaning: "A limit on nesting",
                word: "`depth:`",
                labels: ["maxDepth", "maximumDepth", "depthLimit", "nestingLimit", "maxNesting"]
            ),
            .init(meaning: "The rim of a region", word: "`boundary`", members: ["rim"]),
        ]
    }

    extension Lint.Word {
        internal static func source(in trivia: Trivia) -> Swift::String? {
            for piece in trivia {
                let comment: Swift::String
                switch piece {
                case .lineComment(let text), .docLineComment(let text): comment = text
                default: continue
                }
                let body = comment.drop { $0 == "/" }.drop { $0 == " " }
                guard body.hasPrefix(marker) else { continue }
                var text = body.dropFirst(marker.count).drop { $0 == " " }
                while text.last == " " { text = text.dropLast() }
                return Swift::String(text)
            }
            return nil
        }

        private static let marker = "SOURCE:"
    }
#endif
