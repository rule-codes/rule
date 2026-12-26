#if Command
    internal import Rule

    extension Rule.Composition {
        package enum Log {}
    }

    extension Rule.Composition.Log {
        package static func plain(_ text: Swift.String) -> Swift.String {
            var plain: [Swift.UInt8] = []
            let bytes = Swift.Array(text.utf8)
            var index = 0
            let escape: Swift.UInt8 = 0x1B
            while index < bytes.count {
                if bytes[index] == 0x0A {
                    while plain.last == 0x0D { plain.removeLast() }
                }
                guard bytes[index] == escape, index + 1 < bytes.count else {
                    plain.append(bytes[index])
                    index += 1
                    continue
                }
                switch bytes[index + 1] {
                case Swift.UInt8(ascii: "["):
                    index += 2
                    while index < bytes.count, !(0x40...0x7E).contains(bytes[index]) { index += 1 }
                    index += 1

                case Swift.UInt8(ascii: "]"):
                    index += 2
                    while index < bytes.count {
                        if bytes[index] == 0x07 {
                            index += 1
                            break
                        }
                        if bytes[index] == escape, index + 1 < bytes.count, bytes[index + 1] == Swift.UInt8(ascii: "\\") {
                            index += 2
                            break
                        }
                        index += 1
                    }

                default:
                    index += 2
                }
            }
            return Swift.String(decoding: plain, as: Swift.UTF8.self)
        }

        package static func tests(in text: Swift.String) -> Swift.Int? {
            var testing: Swift.Int?
            var xctest: Swift.Int?
            var whole: Swift.Int?
            var ended = false
            for line in plain(text).split(separator: "\n") {
                if let start = line.firstRange(of: "Test run with "), line[..<start.lowerBound].count <= 3, let count = number(after: "Test run with ", in: line) {
                    testing = (testing ?? 0) + count
                }
                if let count = number(after: "Executed ", in: line) {
                    xctest = count
                    if ended { whole = (whole ?? 0) + count }
                }
                ended =
                    (line.hasPrefix("Test Suite 'All tests' ") || line.hasPrefix("Test Suite 'Selected tests' "))
                    && (line.contains("' passed at ") || line.contains("' failed at "))
            }
            guard testing != nil || xctest != nil else { return nil }
            return (testing ?? 0) + (whole ?? xctest ?? 0)
        }

        package static func failed(in text: Swift.String) -> Swift.Bool {
            let lines = plain(text).split(separator: "\n")
            let unmeasured = unmeasured(in: text)
            let excused = lines.count { isSpread($0, of: unmeasured) }
            for line in lines {
                if line.contains("Test run with "), line.contains(" failed after ") { return true }
                if line.contains("Executed "), let range = line.firstRange(of: " failure") {
                    let digits = line[..<range.lowerBound].reversed().prefix { $0.isASCII && $0.isNumber }.reversed()
                    if let failures = Swift.Int(Swift.String(digits)), failures > excused { return true }
                }
                if !unmeasured.isEmpty, let start = line.firstRange(of: "Test Case '"), let end = line[start.upperBound...].firstRange(of: "' failed"),
                    !unmeasured.contains(Swift.String(line[start.upperBound..<end.lowerBound]))
                {
                    return true
                }
            }
            return false
        }

        package static func unstarted(in text: Swift.String) -> Swift.String? {
            plain(text).split(separator: "\n").first { $0.hasPrefix("error: posix_spawn error") }.map { Swift.String($0.prefix(300)) }
        }

        package static func failure(in text: Swift.String) -> Swift.String? {
            let signs = ["✘", ": error: ", "Fatal error", "Assertion failed", "Precondition failed", "exited with signal", "crashed"]
            for line in plain(text).split(separator: "\n") where signs.contains(where: { line.contains($0) }) {
                return Swift.String(shortened(Swift.String(line)).prefix(600))
            }
            return nil
        }

        package static func shortened(_ line: Swift.String) -> Swift.String {
            let marker = "/\(Rule.Composition.packages)/"
            guard let range = line.firstRange(of: marker) else { return line }
            let start = line[..<range.lowerBound].lastIndex(of: " ").map { line.index(after: $0) } ?? line.startIndex
            return Swift.String(line[..<start]) + Swift.String(line[range.upperBound...])
        }

        private static func number(after prefix: Swift.String, in line: Swift.Substring) -> Swift.Int? {
            guard let range = line.firstRange(of: prefix) else { return nil }
            let digits = line[range.upperBound...].prefix { $0.isASCII && $0.isNumber }
            guard !digits.isEmpty, line[range.upperBound...].dropFirst(digits.count).hasPrefix(" test") else { return nil }
            return Swift.Int(digits)
        }
    }
#endif
