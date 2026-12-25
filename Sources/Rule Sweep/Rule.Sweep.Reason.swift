#if Command
    import Rule
    import Rule_Composition
    package import Sweep

    extension Rule.Sweep {
        package struct Reason: Swift.Sendable, Swift.Hashable {
            package var error: Swift.String?
            package var failed: [Swift.String]
            package var failures: Swift.Int
            package var issues: [Swift.String]
            package var unshown: Swift.Int
            package var running: [Swift.String]
            package var trap: Swift.String?
            package var lines: [Swift.String]
        }
    }

    extension Rule.Sweep.Reason {
        package init(log: Swift.String) {
            let lines = Rule.Composition.Log.plain(log).split(separator: "\n", omittingEmptySubsequences: false).map(Swift.String.init)
            var error: (index: Swift.Int, line: Swift.String)?
            var failed: [Swift.String] = []
            var around: [Swift.ClosedRange<Swift.Int>] = []
            var issues: [Swift.String] = []
            var counted: [Swift.String: Swift.Int] = [:]
            var unshown = 0
            func keep(_ line: Swift.String, of name: Swift.String) {
                let issue = Self.shortened(line.trimmed)
                guard !issues.contains(issue) else { return }
                guard counted[name, default: 0] < Self.most else {
                    unshown += 1
                    return
                }
                counted[name, default: 0] += 1
                issues.append(issue)
            }
            let unmeasured = Rule.Composition.Log.unmeasured(in: log)
            var started: [Swift.String] = []
            var trap: (index: Swift.Int, line: Swift.String, running: [Swift.String])?
            for (index, line) in lines.enumerated() {
                if error == nil, Self.compiler(line) {
                    error = (index, Self.shortened(line))
                }
                if let test = Self.test(line), unmeasured.contains(test.name) {
                    if test.event != .started { started.removeAll { $0 == test.name } } else { started.append(test.name) }
                } else if let test = Self.test(line) {
                    switch test.event {
                    case .started:
                        started.append(test.name)

                    case .passed, .skipped:
                        started.removeAll { $0 == test.name }

                    case .failed:
                        started.removeAll { $0 == test.name }
                        if !failed.contains(test.name) { failed.append(test.name) }
                        if around.count < Self.most { around.append(index - 2...index) }

                    case .issue:
                        if !failed.contains(test.name) { failed.append(test.name) }
                        if around.count < Self.most { around.append(index...index + 1) }
                        keep(line, of: test.name)
                    }
                }
                if let name = Self.expectation(line), !unmeasured.contains(name) {
                    keep(line, of: name)
                }
                if trap == nil, Self.trapped(line) {
                    trap = (index, Self.shortened(line.trimmed), started)
                }
            }
            self.error = error?.line
            self.failed = Swift.Array(failed.prefix(Self.most))
            self.failures = failed.count
            self.issues = issues
            self.unshown = unshown
            self.running = Swift.Array((trap?.running ?? []).suffix(Self.most))
            self.trap = trap?.line
            var ranges: [Swift.ClosedRange<Swift.Int>] = []
            if let error { ranges.append(error.index...error.index + 4) }
            ranges += around
            if let trap { ranges.append(trap.index - 3...trap.index + 2) }
            self.lines = Self.excerpt(lines, around: ranges)
        }

        package var text: Swift.String? {
            var head: [Swift.String] = []
            if let error { head.append("error: \(Self.cut(error, 400))") }
            if !failed.isEmpty {
                let more = failures > failed.count ? " and \(failures - failed.count) more" : ""
                head.append("failed (\(failures)): \(failed.map { Self.cut($0, 120) }.joined(separator: ", "))\(more)")
            }
            if let trap {
                let running = running.isEmpty ? "" : " while \(running.map { Self.cut($0, 120) }.joined(separator: ", ")) ran"
                head.append("trapped\(running): \(Self.cut(trap, 300))")
            }
            guard !head.isEmpty || !issues.isEmpty else { return nil }
            var text = Swift.String(head.joined(separator: "\n").prefix(Self.limit))
            var excerpt = ""
            var room = Self.limit - text.count
            if !lines.isEmpty, room > 0 {
                excerpt = "\nlog:"
                room -= excerpt.count
                for line in lines {
                    let next = "\n" + Self.cut(line, 300)
                    guard next.count <= room else { break }
                    excerpt += next
                    room -= next.count
                }
            }
            if !issues.isEmpty {
                let more = unshown > 0 ? "\nand \(unshown) more issues" : ""
                text += (text.isEmpty ? "" : "\n") + "issues:\n" + issues.joined(separator: "\n") + more
            }
            return text + excerpt
        }
    }

    extension Rule.Sweep.Reason {
        package static func result(_ result: Sweep::Sweep.Result, log: Swift.String) -> Sweep::Sweep.Result {
            guard result.state == .red, !result.detail.contains(" hung: "), let text = Self(log: log).text else { return result }
            var result = result
            result.detail = text
            return result
        }
    }

    extension Rule.Sweep.Reason {
        static func test(_ line: Swift.String) -> (name: Swift.String, event: Event)? {
            if let range = line.firstRange(of: "Test Case '") {
                let rest = line[range.upperBound...]
                guard let close = rest.firstIndex(of: "'") else { return nil }
                let name = Swift.String(rest[..<close])
                let after = rest[rest.index(after: close)...]
                if after.hasPrefix(" started") { return (name, .started) }
                if after.hasPrefix(" passed") { return (name, .passed) }
                if after.hasPrefix(" skipped") { return (name, .skipped) }
                if after.hasPrefix(" failed") { return (name, .failed) }
                return nil
            }
            guard let range = line.firstRange(of: "Test "), line[..<range.lowerBound].count <= 3,
                !line[range.upperBound...].hasPrefix("run ")
            else { return nil }
            let rest = line[range.upperBound...]
            let events: [(Swift.String, Event)] = [
                (" started.", .started), (" passed after ", .passed), (" skipped", .skipped),
                (" failed after ", .failed), (" recorded an issue", .issue),
            ]
            for (word, event) in events {
                guard let found = rest.firstRange(of: word) else { continue }
                var name = rest[..<found.lowerBound]
                if let cases = name.firstRange(of: " with ") { name = name[..<cases.lowerBound] }
                guard !name.isEmpty else { return nil }
                return (Swift.String(name), event)
            }
            return nil
        }

        static func expectation(_ line: Swift.String) -> Swift.String? {
            guard !compiler(line), let range = line.firstRange(of: ": error: ") else { return nil }
            let rest = line[range.upperBound...]
            guard let colon = rest.firstRange(of: " : ") else { return nil }
            return Swift.String(rest[..<colon.lowerBound])
        }

        package static func compiler(_ line: some Swift.StringProtocol) -> Swift.Bool {
            guard let range = line.firstRange(of: ": error: ") else { return false }
            let place = line[..<range.lowerBound].split(separator: ":", omittingEmptySubsequences: false)
            guard place.count >= 3 else { return false }
            let first = line.prefix { $0 != "/" && $0 != "\\" }
            guard !first.contains(" ") else { return false }
            return place.suffix(2).allSatisfy { !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }
        }

        static func trapped(_ line: Swift.String) -> Swift.Bool {
            let signs = [
                "Fatal error", "Precondition failed", "Assertion failed", "exited with signal", "unexpected signal",
                "Illegal instruction", "Segmentation fault", "Trace/breakpoint trap", "Bus error", "Abort trap",
            ]
            return signs.contains { line.contains($0) }
        }

        static func shortened(_ line: Swift.String) -> Swift.String {
            var text = line
            for folder in ["fleet", "checkouts"] {
                for separator in ["/", "\\"] {
                    let marker = "\(separator)\(folder)\(separator)"
                    while let range = text.firstRange(of: marker) {
                        let start = text[..<range.lowerBound].lastIndex(where: { $0 == " " || $0 == "'" || $0 == "\"" }).map { text.index(after: $0) } ?? text.startIndex
                        text.replaceSubrange(start..<range.upperBound, with: "\(folder)/")
                    }
                }
            }
            return text
        }

        static func excerpt(_ lines: [Swift.String], around ranges: [Swift.ClosedRange<Swift.Int>]) -> [Swift.String] {
            guard !lines.isEmpty else { return [] }
            let clamped = ranges.map { Swift.max(0, $0.lowerBound)...Swift.min(lines.indices.last ?? 0, $0.upperBound) }.sorted { $0.lowerBound < $1.lowerBound }
            var merged: [Swift.ClosedRange<Swift.Int>] = []
            for range in clamped {
                if let index = merged.indices.last, range.lowerBound <= merged[index].upperBound + 1 {
                    merged[index] = merged[index].lowerBound...Swift.max(merged[index].upperBound, range.upperBound)
                } else {
                    merged.append(range)
                }
            }
            var excerpt: [Swift.String] = []
            for (number, range) in merged.enumerated() {
                if number > 0 || range.lowerBound > 0 { excerpt.append("…") }
                excerpt += lines[range].map { shortened($0) }.filter { !$0.trimmed.isEmpty }
            }
            return excerpt
        }

        static func cut(_ text: Swift.String, _ most: Swift.Int) -> Swift.String {
            text.count <= most ? text : Swift.String(text.prefix(most - 1)) + "…"
        }
    }

    extension Swift.String {
        fileprivate var trimmed: Swift.String {
            Swift.String(drop { $0.isWhitespace }.reversed().drop { $0.isWhitespace }.reversed())
        }
    }

    extension Rule.Sweep.Reason {

        package static let limit = 2000
        package static let most = 10
    }
#endif
