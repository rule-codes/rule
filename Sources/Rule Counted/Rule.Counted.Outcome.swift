public import Rule_Model

extension Rule.Counted {
    /// What a build or a run of the suite said about its values and calls, read from the tools' output.
    public struct Outcome: Sendable, Hashable {
        /// The values and calls (by test) at whose lines the compiler reported an error.
        public var failed: Swift.Set<Swift.String> = []
        /// The count each call made, by test, as its test printed it.
        public var counted: [Swift.String: Swift.Int] = [:]
        /// The test that started and did not end: the run stopped in it.
        public var crashed: Swift.String?
        /// Whether the compiler reported an error outside the values and calls, which no removal can mend.
        public var elsewhere = false

        public init() {}
    }
}

extension Rule.Counted.Outcome {
    /// The errors of `swift build` in `output` for the suite at a path ending in `file`.
    // swift-linter:disable:next raw concept
    // REASON: the last component of a path the compiler printed, matched as text; it is never opened.
    public static func build(_ output: Swift.String, file: Swift.String, suite: Rule.Counted.Suite) -> Self {
        var outcome = Self()
        for line in output.split(separator: "\n") where line.contains(": error:") {
            guard let place = Self.place(line, file: file) else {
                outcome.elsewhere = true
                continue
            }
            if let owner = suite.owners[place] { outcome.failed.insert(owner) } else { outcome.elsewhere = true }
        }
        return outcome
    }

    /// The counts and the crashed test of `swift test` in `output`.
    // swift-linter:disable:next raw concept
    // REASON: the last component of a path the compiler printed, matched as text; it is never opened.
    public static func run(_ output: Swift.String, file: Swift.String, suite: Rule.Counted.Suite) -> Self {
        var outcome = Self()
        var open: [Swift.String] = []
        let tests = Swift.Set(suite.owners.values)
        for line in output.split(separator: "\n") {
            if let shown = Self.test(in: line), case let name = shown.hasSuffix("()") ? Swift.String(shown.dropLast(2)) : shown,
                tests.contains(name)
            {
                let test = name
                if line.contains("\" started") {
                    open.append(test)
                } else if line.contains("\" passed after") || line.contains("\" failed after") {
                    open.removeAll { $0 == test }
                }
            }
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard fields.count == 4, fields[0].hasSuffix(Rule.Counted.Suite.marker), tests.contains(Swift.String(fields[1])),
                let count = Swift.Int(fields[2])
            else { continue }
            outcome.counted[Swift.String(fields[1])] = count
        }
        outcome.crashed = open.last
        return outcome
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
