#if Command
    internal import Rule
    internal import SwiftParser
    internal import SwiftSyntax
    internal import Diagnostic
    internal import Source
    internal import Text

    extension Rule.Trap {
        struct Text {
            private let bytes: [Swift.UInt8]
            private var ends: [Swift.Int: Swift.Int] = [:]
            private let file: Diagnostic.File

            init(_ text: Swift.String) {
                bytes = Swift.Array(text.utf8)
                for token in Parser.parse(source: text).tokens(viewMode: .sourceAccurate) {
                    ends[token.positionAfterSkippingLeadingTrivia.utf8Offset] = token.endPositionBeforeTrailingTrivia.utf8Offset
                }
                file = Diagnostic.File(content: text)
            }
        }
    }

    extension Rule.Trap.Text {
        func quoted(_ start: Swift.Int, _ end: Swift.Int) -> Swift.String {
            let after = Swift.min(ends[end] ?? end + 1, bytes.count)
            guard start >= 0, start < after else { return "" }
            return Swift.String(decoding: bytes[start..<after], as: Swift.UTF8.self)
        }

        func position(_ offset: Swift.Int) -> (line: Swift.Int, column: Swift.Int) {
            let location = file.location(at: Text::Text.Position(_unchecked: Ordinal(Swift.UInt(offset))))
            return (Swift.Int(location.line.underlying), Swift.Int(bitPattern: location.column.underlying))
        }
    }
#endif
