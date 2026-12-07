public import Rule_Model

extension Rule.Composition {
    /// What the output of `swift build` and `swift test` in the composition says.
    public enum Log {}
}

extension Rule.Composition.Log {
    /// The text without the escape sequences a tool writes for colour and for links.
    public static func plain(_ text: Swift.String) -> Swift.String {
        var plain: [Swift.UInt8] = []
        let bytes = Swift.Array(text.utf8)
        var index = 0
        let escape: Swift.UInt8 = 0x1B
        while index < bytes.count {
            guard bytes[index] == escape, index + 1 < bytes.count else {
                plain.append(bytes[index])
                index += 1
                continue
            }
            switch bytes[index + 1] {
            case Swift.UInt8(ascii: "["):
                // A control sequence ends with a byte from @ to ~.
                index += 2
                while index < bytes.count, !(0x40...0x7E).contains(bytes[index]) { index += 1 }
                index += 1

            case Swift.UInt8(ascii: "]"):
                // An operating system command ends with BEL or with ESC \.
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

    /// The number of tests a run of `swift test` reports: the last count of Swift Testing ("Test run with 12
    /// tests") and the last of XCTest ("Executed 3 tests"), added; `nil` when it reports neither.
    public static func tests(in text: Swift.String) -> Swift.Int? {
        var testing: Swift.Int?
        var xctest: Swift.Int?
        for line in plain(text).split(separator: "\n") {
            if let count = number(after: "Test run with ", in: line) { testing = count }
            if let count = number(after: "Executed ", in: line) { xctest = count }
        }
        guard testing != nil || xctest != nil else { return nil }
        return (testing ?? 0) + (xctest ?? 0)
    }

    /// Whether a run's output says that a test run failed: a line of Swift Testing ("Test run with … failed") or
    /// of XCTest ("Executed 3 tests, with 1 failure"). A runner may end with status 0 all the same.
    public static func failed(in text: Swift.String) -> Swift.Bool {
        for line in plain(text).split(separator: "\n") {
            if line.contains("Test run with "), line.contains(" failed after ") { return true }
            if line.contains("Executed "), let range = line.firstRange(of: ", with ") {
                let digits = line[range.upperBound...].prefix { $0.isASCII && $0.isNumber }
                if let failures = Swift.Int(digits), failures > 0 { return true }
            }
        }
        return false
    }

    /// The first line of a run of `swift test` that says what failed, at most 600 characters long, with the path
    /// before a member's directory taken out.
    public static func failure(in text: Swift.String) -> Swift.String? {
        let signs = ["✘", ": error: ", "Fatal error", "Assertion failed", "Precondition failed", "exited with signal", "crashed"]
        for line in plain(text).split(separator: "\n") where signs.contains(where: { line.contains($0) }) {
            return Swift.String(shortened(Swift.String(line)).prefix(600))
        }
        return nil
    }

    /// A line with the path before the composition's `packages/` taken out, so that it starts at the member.
    public static func shortened(_ line: Swift.String) -> Swift.String {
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
