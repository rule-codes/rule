#if Command
    package import File_System
    package import Rule

    extension Rule.Counted {
        package struct Outcome: Sendable, Hashable {
            package var failed: Swift.Set<Swift.String> = []
            package var messages: [Swift.String: Swift.String] = [:]
            package var counted: [Swift.String: Swift.Int] = [:]
            package var expected: [Swift.String: Swift.Int] = [:]
            package var grown: [Swift.String: Grown] = [:]
            package var crashed: Swift.String?
            package var trapped: Swift.String?
            package var timedOut: Swift.Set<Swift.String> = []
            package var elsewhere = false
            package var ambiguous: Swift.Set<Swift.String> = []

            package init() {}
        }
    }

    extension Rule.Counted.Outcome {
        package static func build(_ output: Swift.String, file: File.Path.Component, suite: Rule.Counted.Suite) -> Self {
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
                if let name = Self.ambiguous(line) { outcome.ambiguous.insert(name) }
                if outcome.messages[owner] == nil, let range = line.firstRange(of: ": error: ") {
                    outcome.messages[owner] = Swift.String(line[range.upperBound...])
                }
            }
            return outcome
        }

        package static func run(_ output: Swift.String, file: File.Path.Component, suite: Rule.Counted.Suite) -> Self {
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
                if line.contains("Fatal error: 'try!'"), let place = Self.place(line, file: file) {
                    outcome.trapped = suite.owners[place]
                }
                let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
                if fields.count == 4, fields[0].hasSuffix(Rule.Counted.Suite.Marker.timedOut), fields[3] == suite.module {
                    outcome.timedOut.insert(Swift.String(fields[1]))
                    continue
                }
                if fields.count == 8, fields[0].hasSuffix(Rule.Counted.Suite.Marker.grown), fields[7] == suite.module,
                    let size = Swift.Int(fields[2]), let smallCalls = Swift.Int(fields[3]), let largeCalls = Swift.Int(fields[4]),
                    let smallBytes = Swift.Int(fields[5]), let largeBytes = Swift.Int(fields[6])
                {
                    outcome.grown[Swift.String(fields[1])] = .init(
                        size: size,
                        small: .init(calls: smallCalls, bytes: smallBytes),
                        large: .init(calls: largeCalls, bytes: largeBytes)
                    )
                    continue
                }
                guard fields.count == 5, fields[0].hasSuffix(Rule.Counted.Suite.Marker.counted), fields[4] == suite.module,
                    let count = Swift.Int(fields[2]), let expected = Swift.Int(fields[3])
                else { continue }
                outcome.counted[Swift.String(fields[1])] = count
                outcome.expected[Swift.String(fields[1])] = expected
            }
            outcome.crashed = open.last
            return outcome
        }

        package static func errors(_ output: Swift.String) -> [Swift.String] {
            var seen: Swift.Set<Swift.String> = []
            var lines: [Swift.String] = []
            let all = plain(output).split(separator: "\n").map(Swift.String.init)
            for line in all where line.contains("error:") && !line.hasPrefix("error: Build failed") && !line.contains("failed with a nonzero exit code") {
                if seen.insert(line).inserted { lines.append(line) }
            }
            return lines.isEmpty ? all.filter { !$0.allSatisfy(\.isWhitespace) }.suffix(20).map { $0 } : lines
        }

        package static func written(_ output: Swift.String, test: Swift.String) -> Swift.String? {
            let folder = "/Tests/\(test)/Written/"
            let target = test.hasSuffix(" Allocations") ? Swift.String(test.dropLast(12)) : test
            for line in plain(output).split(separator: "\n") where line.contains(": error: ") {
                guard let start = line.firstRange(of: folder) else { continue }
                let rest = line[start.upperBound...]
                guard let end = rest.firstRange(of: ".swift:") else { continue }
                var parts = rest[..<end.lowerBound].split(separator: "/").map(Swift.String.init)
                guard let copy = parts.popLast() else { continue }
                let prefix = (["Written"] + parts).joined(separator: " ") + " "
                parts.append(copy.hasPrefix(prefix) ? Swift.String(copy.dropFirst(prefix.count)) : copy)
                return "Tests/Allocations/\(target)/\(parts.joined(separator: "/")).swift:\(rest[end.upperBound...])"
            }
            return nil
        }

        package static func unnamed(_ output: Swift.String, test: Swift.String) -> Swift.Bool {
            plain(output).split(separator: "\n").contains { $0.contains("/Tests/\(test)/\(Rule.Counted.Suite.names):") && $0.contains(": error: ") }
        }

        static func ambiguous(_ line: Swift.Substring) -> Swift.String? {
            guard let start = line.firstRange(of: ": error: '"), let end = line.firstRange(of: "' is ambiguous for type lookup in this context"),
                start.upperBound < end.lowerBound
            else { return nil }
            return Swift.String(line[start.upperBound..<end.lowerBound])
        }

        package static func dependencies(_ output: Swift.String, package: Swift.String) -> [Swift.String] {
            var found: Swift.Set<Swift.String> = []
            for line in plain(output).split(separator: "\n") where line.contains(": error:") {
                guard let range = line.firstRange(of: "/checkouts/") else { continue }
                let name = line[range.upperBound...].prefix { $0 != "/" }
                if !name.isEmpty, name.lowercased() != package.lowercased() { found.insert(Swift.String(name)) }
            }
            return found.sorted()
        }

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

        static func place(_ line: Swift.Substring, file: File.Path.Component) -> Swift.Int? {
            guard let range = line.firstRange(of: "\(file):") else { return nil }
            let digits = line[range.upperBound...].prefix { $0.isNumber }
            return Swift.Int(digits)
        }

        static func test(in line: Swift.Substring) -> Swift.String? {
            guard let start = line.firstRange(of: "Test \"") else { return nil }
            let rest = line[start.upperBound...]
            guard let end = rest.ranges(of: "\" ").last else { return nil }
            return Swift.String(rest[..<end.lowerBound])
        }
    }
#endif
