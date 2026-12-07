public import Rule_Model

extension Rule.Counted {
    /// What a build or a run of the suite said about its values and calls, read from the tools' output.
    public struct Outcome: Sendable, Hashable {
        /// The values and calls (by test) at whose lines the compiler reported an error.
        public var failed: Swift.Set<Swift.String> = []
        /// The first message the compiler gave for each value or call in `failed`.
        public var messages: [Swift.String: Swift.String] = [:]
        /// The count each call made, by test, as its test printed it.
        public var counted: [Swift.String: Swift.Int] = [:]
        /// The count each call expected, by test, as its test printed it.
        public var expected: [Swift.String: Swift.Int] = [:]
        /// The test that started and did not end: the run stopped in it.
        public var crashed: Swift.String?
        /// Whether the compiler reported an error outside the values and calls, which no removal can mend.
        public var elsewhere = false

        public init() {}
    }
}

extension Rule.Counted.Outcome {
    /// What a person must write for a call the compiler refused with `message`: a fixed reason, so reasons can be
    /// tallied; the message itself goes with it.
    public static func reason(compiler message: Swift.String) -> Swift.String {
        "the compiler refused its call"
    }

    /// The errors of `swift build` in `output` for the suite at a path ending in `file`.
    // swift-linter:disable:next raw concept
    // REASON: the last component of a path the compiler printed, matched as text; it is never opened.
    public static func build(_ output: Swift.String, file: Swift.String, suite: Rule.Counted.Suite) -> Self {
        var outcome = Self()
        for line in plain(output).split(separator: "\n") where line.contains(": error:") {
            guard let place = Self.place(line, file: file) else {
                outcome.elsewhere = true
                continue
            }
            guard let owner = suite.owners[place] else {
                outcome.elsewhere = true
                continue
            }
            outcome.failed.insert(owner)
            if outcome.messages[owner] == nil, let range = line.firstRange(of: ": error: ") {
                outcome.messages[owner] = Swift.String(line[range.upperBound...])
            }
        }
        return outcome
    }

    /// The counts and the crashed test of `swift test` in `output`: every line a test printed with the marker,
    /// the generated calls' and the hand-written ones'.
    // swift-linter:disable:next raw concept
    // REASON: the last component of a path the compiler printed, matched as text; it is never opened.
    public static func run(_ output: Swift.String, file: Swift.String, suite: Rule.Counted.Suite) -> Self {
        var outcome = Self()
        var open: [Swift.String] = []
        for line in plain(output).split(separator: "\n") {
            if let shown = Self.test(in: line), case let name = shown.hasSuffix("()") ? Swift.String(shown.dropLast(2)) : shown {
                let test = name
                if line.contains("\" started") {
                    open.append(test)
                } else if line.contains("\" passed after") || line.contains("\" failed after") {
                    open.removeAll { $0 == test }
                }
            }
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard fields.count == 5, fields[0].hasSuffix(Rule.Counted.Suite.marker), fields[4] == suite.module,
                let count = Swift.Int(fields[2]), let expected = Swift.Int(fields[3])
            else { continue }
            outcome.counted[Swift.String(fields[1])] = count
            outcome.expected[Swift.String(fields[1])] = expected
        }
        outcome.crashed = open.last
        return outcome
    }

    /// The compiler's error lines in `output`, without color codes, each once, in order; the last lines of the
    /// output when it names no error.
    public static func errors(_ output: Swift.String) -> [Swift.String] {
        var seen: Swift.Set<Swift.String> = []
        var lines: [Swift.String] = []
        let all = plain(output).split(separator: "\n").map(Swift.String.init)
        for line in all where line.contains("error:") && !line.hasPrefix("error: Build failed") && !line.contains("failed with a nonzero exit code") {
            if seen.insert(line).inserted { lines.append(line) }
        }
        return lines.isEmpty ? all.filter { !$0.allSatisfy(\.isWhitespace) }.suffix(20).map { $0 } : lines
    }

    /// `text` without ANSI color codes: the compiler colors its diagnostics.
    static func plain(_ text: Swift.String) -> Swift.String {
        guard text.contains("\u{1B}") else { return text }
        var result = ""
        var escaping = false
        for character in text {
            if escaping {
                if character.isLetter { escaping = false }
                continue
            }
            if character == "\u{1B}" {
                escaping = true
                continue
            }
            result.append(character)
        }
        return result
    }

    /// The line in the suite a diagnostic `…/<file>:<line>:<column>: …` points at.
    static func place(_ line: Swift.Substring, file: Swift.String) -> Swift.Int? {
        guard let range = line.firstRange(of: "\(file):") else { return nil }
        let digits = line[range.upperBound...].prefix { $0.isNumber }
        return Swift.Int(digits)
    }

    /// The name in `Test "<name>" …`.
    static func test(in line: Swift.Substring) -> Swift.String? {
        guard let start = line.firstRange(of: "Test \"") else { return nil }
        let rest = line[start.upperBound...]
        guard let end = rest.ranges(of: "\" ").last else { return nil }
        return Swift.String(rest[..<end.lowerBound])
    }
}
