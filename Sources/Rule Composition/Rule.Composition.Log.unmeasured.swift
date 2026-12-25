#if Command
    internal import Rule

    extension Rule.Composition.Log {
        package static func unmeasured(in text: Swift.String) -> Swift.Set<Swift.String> {
            var spread: Swift.Set<Swift.String> = []
            var otherwise: Swift.Set<Swift.String> = []
            for line in plain(text).split(separator: "\n") {
                guard let stated = stated(by: line) else { continue }
                if spreads(stated.message) { spread.insert(stated.test) } else { otherwise.insert(stated.test) }
            }
            return spread.subtracting(otherwise)
        }

        package static func isSpread(_ line: some Swift.StringProtocol, of tests: Swift.Set<Swift.String>) -> Swift.Bool {
            guard let stated = stated(by: Swift.Substring(line)) else { return false }
            return tests.contains(stated.test) && spreads(stated.message)
        }

        package static func passed(exit code: some Swift.BinaryInteger, _ text: Swift.String) -> Swift.Bool {
            guard !failed(in: text) else { return false }
            if code == 0 { return true }
            guard code == 1, !unmeasured(in: text).isEmpty else { return false }
            let lines = plain(text).split(separator: "\n")
            let crashes = ["unexpected signal", "exited with signal", "Fatal error"]
            guard !lines.contains(where: { line in crashes.contains { line.contains($0) } }) else { return false }
            return lines.contains { line in
                (line.hasPrefix("Test Suite 'All tests' ") || line.hasPrefix("Test Suite 'Selected tests' ")) && line.contains(" failed at ")
            }
        }

        package static func note(_ detail: Swift.String, _ text: Swift.String) -> Swift.String {
            let tests = unmeasured(in: text).sorted()
            guard !tests.isEmpty else { return detail }
            let note = "could not be measured: \(tests.joined(separator: ", "))"
            return detail.isEmpty ? note : "\(detail); \(note)"
        }

        package static func stated(by line: Swift.Substring) -> (test: Swift.String, message: Swift.Substring)? {
            guard let error = line.firstRange(of: ": error: ") else { return nil }
            let rest = line[error.upperBound...]
            guard let colon = rest.firstRange(of: " : ") else { return nil }
            return (Swift.String(rest[..<colon.lowerBound]), rest[colon.upperBound...])
        }

        static func spreads(_ message: Swift.Substring) -> Swift.Bool {
            var rest = message
            func take(_ words: Swift.String) -> Swift.Bool {
                guard rest.hasPrefix(words) else { return false }
                rest = rest.dropFirst(words.count)
                return true
            }
            func takeNumber() -> Swift.Bool {
                let digits = rest.prefix { ($0.isASCII && $0.isNumber) || $0 == "." }
                rest = rest.dropFirst(digits.count)
                return !digits.isEmpty
            }
            return take("failed: The relative standard deviation of the measurements is ") && takeNumber()
                && take("% which is higher than the max allowed of ") && takeNumber() && take("%.") && rest.isEmpty
        }
    }
#endif
