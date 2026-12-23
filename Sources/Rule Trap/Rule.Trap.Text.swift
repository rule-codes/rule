#if Command
    internal import Rule
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Trap {
        struct Text {
            private let bytes: [Swift.UInt8]
            private var ends: [Swift.Int: Swift.Int] = [:]
            private var lines: [Swift.Int] = [0]

            init(_ text: Swift.String) {
                bytes = Swift.Array(text.utf8)
                for token in Parser.parse(source: text).tokens(viewMode: .sourceAccurate) {
                    ends[token.positionAfterSkippingLeadingTrivia.utf8Offset] = token.endPositionBeforeTrailingTrivia.utf8Offset
                }
                for (offset, byte) in bytes.enumerated() where byte == 10 {
                    lines.append(offset + 1)
                }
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
            var low = 0
            var high = lines.count - 1
            while low < high {
                let middle = (low + high + 1) / 2
                if lines[middle] <= offset { low = middle } else { high = middle - 1 }
            }
            return (low + 1, offset - lines[low] + 1)
        }
    }
#endif
