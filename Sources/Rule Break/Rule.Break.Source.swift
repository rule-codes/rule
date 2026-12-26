#if Command
    package import Git
    package import Rule
    internal import SwiftOperators
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Break {
        package struct Source: Sendable {
            package let breaks: [Rule.Break]
            let bytes: [Swift.UInt8]

            package init(_ text: Swift.String, file: Git::Git.Path, uses: Rule.Break.Uses? = nil, platform: Rule.Break.Platform = .init()) {
                bytes = Swift.Array(text.utf8)
                let tree = OperatorTable.standardOperators.foldAll(Parser.parse(source: text)) { _ in }
                let converter = SourceLocationConverter(fileName: file.rawValue, tree: tree)
                let own = Rule.Break.Uses([text])
                let visitor = Visitor(file: file, converter: converter, uses: uses ?? own, own: own, platform: platform)
                visitor.walk(tree)
                breaks = visitor.breaks
            }
        }
    }

    extension Rule.Break.Source {
        package func written(_ breaks: [Swift.Int: Rule.Break]) -> Swift.String {
            let ordered = breaks.sorted { ($0.value.span.lowerBound, $1.value.span.upperBound) < ($1.value.span.lowerBound, $0.value.span.upperBound) }
            return Swift.String(decoding: rendered(0..<bytes.count, ordered[...]), as: Swift.UTF8.self)
        }

        private func rendered(_ span: Swift.Range<Swift.Int>, _ breaks: Swift.ArraySlice<(key: Swift.Int, value: Rule.Break)>) -> [Swift.UInt8] {
            var result: [Swift.UInt8] = []
            var position = span.lowerBound
            for index in breaks.indices {
                let (number, change) = breaks[index]
                guard change.span.lowerBound >= position, change.span.upperBound <= span.upperBound else { continue }
                result += bytes[position..<change.span.lowerBound]
                for piece in change.pieces {
                    switch piece {
                    case .text(let text): result += text.utf8
                    case .number: result += "\(number)".utf8
                    case .source(let inner): result += rendered(inner, breaks[(index + 1)...])
                    }
                }
                position = change.span.upperBound
            }
            return result + bytes[position..<span.upperBound]
        }
    }
#endif
