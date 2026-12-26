#if Command
    import Rule

    extension Rule.Sweep.XUnit {
        package static func report(ofXCTest log: Swift.String, listed: [Swift.String]) -> Swift.String? {
            let known = Swift.Set(listed)
            var order: [Swift.String] = []
            var within: [Swift.String: Swift.String] = [:]
            var running: Swift.Set<Swift.String> = []
            var said: [Swift.String: Swift.String] = [:]
            var keys: [Swift.String: Swift.String] = [:]
            for line in log.split(whereSeparator: \.isNewline).map(Swift.String.init) {
                guard line.contains("Test Case '"), let test = Rule.Sweep.Reason.test(line) else {
                    if let (name, text) = Rule.Sweep.Unpassed.statement(line), said[name] == nil { said[name] = text }
                    continue
                }
                let key = keys[test.name] ?? Rule.Sweep.Unpassed.canonical(test.name, among: listed)
                keys[test.name] = key
                guard known.contains(key) else { continue }
                switch test.event {
                case .started:
                    if within[key] == nil {
                        within[key] = ""
                        order.append(key)
                    }
                    running.insert(key)

                case .passed:
                    running.remove(key)

                case .skipped:
                    running.remove(key)
                    if within[key] == "" { within[key] = "<skipped />" }

                case .failed:
                    running.remove(key)
                    within[key] = "<failure message=\"\(escaped(said[test.name] ?? "XCTest reports that it failed"))\" />"

                case .issue:
                    break
                }
            }
            for key in running {
                within[key] = "<failure message=\"it did not end\" />"
            }
            let cases = order.compactMap { key -> Swift.String? in
                guard let slash = key.lastIndex(of: "/") else { return nil }
                let suite = escaped(Swift.String(key[..<slash]))
                let name = escaped(Swift.String(key[key.index(after: slash)...]))
                return "<testcase classname=\"\(suite)\" name=\"\(name)\">\(within[key] ?? "")</testcase>"
            }
            return cases.isEmpty ? nil : "<testsuites><testsuite>\n\(cases.joined(separator: "\n"))\n</testsuite></testsuites>\n"
        }
    }
#endif
