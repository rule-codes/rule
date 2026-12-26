#if Command
    internal import JSON
    internal import Rule

    extension Rule.Fork.Oracle {
        package struct Hang: Swift.Sendable, Swift.Equatable {
            package var limit: Swift.String
            package var tests: [Swift.String]
            package var last: [Swift.String]
            package var half: [Swift.String]?

            package init(limit: Swift.String, events: Swift.String, running: Swift.String, log: Swift.String) {
                self.limit = limit
                let xctest = Self.xctest(in: running)
                let recorded = Self.unended(in: events)
                let logged = Self.logged(in: log)
                let testing = recorded.isEmpty && xctest.isEmpty ? logged.unended : recorded
                let found = testing + xctest
                tests = found
                half = !recorded.isEmpty || (xctest.isEmpty && logged.started) ? testing : nil
                last = found.isEmpty ? log.split(whereSeparator: \.isNewline).suffix(20).map(Swift.String.init) : []
            }
        }
    }

    extension Rule.Fork.Oracle.Hang {
        package var message: Swift.String {
            let start = "the oracle ended `swift test` at its time limit (\(limit)), so this is no crash of the tests; "
            guard tests.isEmpty else {
                let named = tests.prefix(20).joined(separator: ", ")
                return "\(start)started and not ended: \(named)\(tests.count > 20 ? " and \(tests.count - 20) more" : "")"
            }
            return "\(start)which tests hung cannot be told, the last lines of the log: \(last.joined(separator: " | "))"
        }

        package static func unended(in events: Swift.String) -> [Swift.String] {
            var open: [Swift.String] = []
            for line in events.split(whereSeparator: \.isNewline) {
                guard let record = Self.record(Swift.String(line)), Swift.String(record["kind"]) == "event" else { continue }
                let payload = record["payload"]
                guard let test = Self.function(Swift.String(payload["testID"])) else { continue }
                switch Swift.String(payload["kind"]) {
                case "testStarted": open.append(test)
                case "testEnded", "testSkipped": open.removeAll { $0 == test }
                default: continue
                }
            }
            return open
        }

        package static func logged(in log: Swift.String) -> (started: Swift.Bool, unended: [Swift.String]) {
            var started = false
            var open: [Swift.String] = []
            for line in log.split(whereSeparator: \.isNewline) {
                let text = line.drop { !$0.isLetter }
                guard text.hasPrefix("Test ") else { continue }
                let rest = Swift.String(text.dropFirst(5))
                guard !["run ", "case ", "Case ", "Suite "].contains(where: rest.hasPrefix) else { continue }
                if rest.hasSuffix(" started.") {
                    started = true
                    open.append(Swift.String(rest.dropLast(" started.".count)))
                } else if !rest.contains(" recorded "), [" passed after ", " failed after ", " skipped"].contains(where: rest.contains) {
                    let ended = open.indices.filter { rest.hasPrefix(open[$0] + " ") }.max { open[$0].count < open[$1].count }
                    if let ended { open.remove(at: ended) }
                }
            }
            return (started, open)
        }

        package static func xctest(in running: Swift.String) -> [Swift.String] {
            var seen: Swift.Set<Swift.String> = []
            return running.split(whereSeparator: \.isWhitespace).map(Swift.String.init).filter { word in
                guard !word.hasPrefix("/"), !word.hasPrefix("-"), let slash = word.firstIndex(of: "/") else { return false }
                return word[..<slash].contains(".") && seen.insert(word).inserted
            }
        }

        private static func function(_ identifier: Swift.String) -> Swift.String? {
            guard let slash = identifier.lastIndex(of: "/"), identifier[slash...].contains(".swift:") else { return nil }
            return Swift.String(identifier[..<slash])
        }

        private static func record(_ line: Swift.String) -> JSON? {
            do {
                return try JSON.parse(line)
            } catch {
                return nil
            }
        }
    }
#endif
