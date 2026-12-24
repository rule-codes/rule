#if Command
    import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Source {
        package enum Literals {}
    }

    extension Rule.Source.Literals {
        private static let removable: [(bytes: [Swift.UInt8], code: Swift.String)] = [
            (Swift.Array("\u{AD}".utf8), "00AD"),
            (Swift.Array("\u{200B}".utf8), "200B"),
            (Swift.Array("\u{200C}".utf8), "200C"),
            (Swift.Array("\u{2060}".utf8), "2060"),
            (Swift.Array("\u{FEFF}".utf8), "FEFF"),
        ]

        package static func altered(_ before: [Swift.UInt8], to after: [Swift.UInt8]) -> Swift.Bool {
            var remaining = values(in: before)[...]
            for value in values(in: after) {
                guard let found = remaining.firstIndex(of: value) else { return true }
                remaining = remaining[remaining.index(after: found)...]
            }
            return false
        }

        package static func escaped(_ contents: [Swift.UInt8]) -> [Swift.UInt8] {
            var result: [Swift.UInt8] = []
            var copied = 0
            for segment in visited(contents).segments {
                var index = segment.range.lowerBound
                while index < segment.range.upperBound {
                    let rest = contents[index..<segment.range.upperBound]
                    guard let found = removable.first(where: { rest.starts(with: $0.bytes) }) else {
                        index += 1
                        continue
                    }
                    result += contents[copied..<index]
                    result += "\\\(segment.pounds)u{\(found.code)}".utf8
                    index += found.bytes.count
                    copied = index
                }
            }
            return result + contents[copied...]
        }

        private static func values(in contents: [Swift.UInt8]) -> [Swift.String] {
            visited(contents).values
        }

        private static func visited(_ contents: [Swift.UInt8]) -> Visitor {
            let visitor = Visitor()
            visitor.walk(Parser.parse(source: Swift.String(decoding: contents, as: Swift.UTF8.self)))
            return visitor
        }
    }

    extension Rule.Source.Literals {
        private final class Visitor: SyntaxVisitor {
            var values: [Swift.String] = []
            var segments: [(pounds: Swift.String, range: Swift.Range<Swift.Int>)] = []

            init() {
                super.init(viewMode: .sourceAccurate)
            }

            override func visit(_ node: StringLiteralExprSyntax) -> SyntaxVisitorContinueKind {
                var value = ""
                for segment in node.segments {
                    guard let piece = segment.as(StringSegmentSyntax.self) else {
                        value += "\u{0}"
                        continue
                    }
                    let text = piece.content.text
                    value += text
                    let start = piece.content.positionAfterSkippingLeadingTrivia.utf8Offset
                    segments.append((node.openingPounds?.text ?? "", start..<start + text.utf8.count))
                }
                values.append(value)
                return .visitChildren
            }

            override func visit(_ node: RegexLiteralExprSyntax) -> SyntaxVisitorContinueKind {
                values.append(node.trimmedDescription)
                return .visitChildren
            }
        }
    }
#endif
