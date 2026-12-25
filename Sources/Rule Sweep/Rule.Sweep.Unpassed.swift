#if Command
    import Rule
    import Rule_Composition
    package import Sweep

    extension Rule.Sweep {
        package enum Unpassed {}
    }

    extension Rule.Sweep.Unpassed {
        package static func tests(log: Swift.String, reports: [Swift.String] = [], listed: [Swift.String] = []) -> [Sweep::Sweep.Unpassed] {
            var found: [Swift.String: Sweep::Sweep.Unpassed] = [:]
            for test in reported(in: reports) + logged(in: log, listed: listed) where found[test.test] == nil { found[test.test] = test }
            return found.values.sorted { $0.test < $1.test }
        }

        static func reported(in reports: [Swift.String]) -> [Sweep::Sweep.Unpassed] {
            var found: [Sweep::Sweep.Unpassed] = []
            for report in reports {
                var current: Swift.String?
                Rule.Sweep.XUnit.elements(in: report) { element, after in
                    if element.hasPrefix("<testcase") {
                        let suite = Rule.Sweep.XUnit.plain(Rule.Sweep.XUnit.attribute("classname", in: element))
                        current = "\(suite)/\(Rule.Sweep.XUnit.plain(Rule.Sweep.XUnit.attribute("name", in: element)))"
                        return
                    }
                    let isSkip = element.hasPrefix("<skipped")
                    guard isSkip || element.hasPrefix("<failure") || element.hasPrefix("<error"), let test = current else { return }
                    var said = Rule.Sweep.XUnit.plain(Rule.Sweep.XUnit.attribute("message", in: element))
                    if said.isEmpty, !element.hasSuffix("/") { said = Rule.Sweep.XUnit.plain(after[..<(after.firstIndex(of: "<") ?? after.endIndex)]) }
                    found.append(.init(test: test, outcome: isSkip ? .skipped : .failed, reason: reason(said)))
                    current = nil
                }
            }
            return found
        }

        static func logged(in log: Swift.String, listed: [Swift.String]) -> [Sweep::Sweep.Unpassed] {
            var said: [Swift.String: Swift.String] = [:]
            var running: [Swift.String] = []
            var ended: [(name: Swift.String, outcome: Sweep::Sweep.Unpassed.Outcome)] = []
            var trap: Swift.String?
            let unmeasured = Rule.Composition.Log.unmeasured(in: log)
            for line in Rule.Composition.Log.plain(log).split(separator: "\n").map(Swift.String.init) {
                if trap == nil, Rule.Sweep.Reason.trapped(line) { trap = Rule.Sweep.Reason.shortened(line) }
                if line.contains("Test Case '"), let test = Rule.Sweep.Reason.test(line) {
                    switch test.event {
                    case .started:
                        running.append(test.name)

                    case .passed, .failed, .skipped:
                        running.removeAll { $0 == test.name }
                        if test.event != .passed { ended.append((test.name, test.event == .failed ? .failed : .skipped)) }

                    case .issue:
                        break
                    }
                    continue
                }
                guard let (name, text) = statement(line), said[name] == nil else { continue }
                said[name] = text
            }
            return ended.map {
                .init(test: canonical($0.name, among: listed), outcome: unmeasured.contains($0.name) ? .unmeasured : $0.outcome, reason: reason(said[$0.name] ?? ""))
            }
                + running.map { .init(test: canonical($0, among: listed), outcome: .failed, reason: reason(said[$0] ?? trap ?? "it did not end")) }
        }

        static func statement(_ line: Swift.String) -> (name: Swift.String, text: Swift.String)? {
            if let mark = line.firstRange(of: " : Test skipped") {
                guard let colon = line[..<mark.lowerBound].ranges(of: ": ").last else { return nil }
                let text = line[mark.upperBound...].drop { " -:".contains($0) }
                return (Swift.String(line[colon.upperBound..<mark.lowerBound]), Swift.String(text))
            }
            guard let error = line.firstRange(of: ": error: ") else { return nil }
            let rest = line[error.upperBound...]
            guard let colon = rest.firstRange(of: " : ") else { return nil }
            return (Swift.String(rest[..<colon.lowerBound]), Swift.String(rest[colon.upperBound...]))
        }

        static func canonical(_ name: Swift.String, among listed: [Swift.String]) -> Swift.String {
            if name.hasPrefix("-["), name.hasSuffix("]") {
                return name.dropFirst(2).dropLast().split(separator: " ", maxSplits: 1).joined(separator: "/")
            }
            guard let dot = name.lastIndex(of: ".") else { return name }
            let test = "\(name[..<dot])/\(name[name.index(after: dot)...])"
            let lines = Swift.Set(listed.filter { $0.hasSuffix(".\(test)") })
            return lines.count == 1 ? lines.first ?? test : test
        }

        static func reason(_ text: Swift.String) -> Swift.String? {
            text.isEmpty ? nil : Swift.String(text.prefix(limit))
        }

        static let limit: Swift.Int = 300
    }
#endif
