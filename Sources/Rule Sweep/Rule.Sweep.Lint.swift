public import JSON
public import Rule

extension Rule.Sweep {
    public struct Lint: Swift.Sendable, Swift.Equatable {
        public var findings: [(tool: Swift.String, count: Swift.Int)]
        public var notes: [(tool: Swift.String, count: Swift.Int)]
        public var rules: [Count]
        public var unmeasured: [Swift.String]
        public var measurements: Swift.Int
        public var reason: Swift.String

        public init(report: JSON) {
            let measurements = report["measurements"].array ?? []
            let measured = measurements.filter { Swift.String($0["verdict"]["state"]) != "unmeasured" }
            var findings: [Swift.String: Swift.Int] = [:]
            var notes: [Swift.String: Swift.Int] = [:]
            var rules: [Count: Swift.Int] = [:]
            for measurement in measured {
                let tool = Swift.String(measurement["engine"])
                findings[tool, default: 0] += 0
                notes[tool, default: 0] += 0
                for finding in measurement["verdict"]["findings"].array ?? [] {
                    let severity = finding["severity"].isNull ? "warning" : Swift.String(finding["severity"])
                    if severity == "note" { notes[tool, default: 0] += 1 } else { findings[tool, default: 0] += 1 }
                    let token = Swift.String(finding["rule"]["token"])
                    let identifier = Swift.String(finding["identifier"])
                    let name = !token.isEmpty ? token : !identifier.isEmpty ? identifier : "unknown"
                    rules[.init(tool: tool, rule: name, severity: severity, findings: 0), default: 0] += 1
                }
            }
            let unmeasured = measurements.filter { Swift.String($0["verdict"]["state"]) == "unmeasured" }
            self.findings = findings.keys.sorted().map { ($0, findings[$0] ?? 0) }
            self.notes = notes.keys.sorted().map { ($0, notes[$0] ?? 0) }
            self.rules = rules.map { key, count in
                var rule = key
                rule.findings = count
                return rule
            }.sorted { ($0.tool, $0.rule, $0.severity) < ($1.tool, $1.rule, $1.severity) }
            self.unmeasured = Swift.Set(unmeasured.map { Swift.String($0["engine"]) }).sorted()
            self.measurements = measurements.count
            self.reason =
                unmeasured.first.map { measurement in
                    let reason = measurement["verdict"]["reasons"].array?.first ?? .null
                    return "\(Swift.String(measurement["engine"])): \(Swift.String(reason["code"])) \(Swift.String(reason["detail"]))"
                } ?? ""
        }
    }
}

extension Rule.Sweep.Lint {
    public struct Count: Swift.Sendable, Swift.Hashable {
        public var tool: Swift.String
        public var rule: Swift.String
        public var severity: Swift.String
        public var findings: Swift.Int

        public init(tool: Swift.String, rule: Swift.String, severity: Swift.String, findings: Swift.Int) {
            self.tool = tool
            self.rule = rule
            self.severity = severity
            self.findings = findings
        }
    }

    public var complete: Swift.Bool { measurements > 0 && unmeasured.isEmpty }

    public var counted: [Swift.String: Swift.Int] {
        var counted: [Swift.String: Swift.Int] = [:]
        for rule in rules where rule.severity != "note" { counted["\(rule.tool) \(rule.rule)", default: 0] += rule.findings }
        return counted
    }

    public var total: Swift.Int { findings.reduce(0) { $0 + $1.count } }

    public func line(
        name: Swift.String,
        sha: Swift.String,
        source: Swift.Int,
        package: Swift.Int,
        first: Swift.String,
        packageFirst: Swift.String,
        seconds: Swift.Int
    ) -> JSON {
        func counts(_ pairs: [(tool: Swift.String, count: Swift.Int)]) -> JSON {
            .object(pairs.map { ($0.tool, .number($0.count)) })
        }
        return .object([
            ("name", .string(name)),
            ("sha", .string(sha)),
            ("measured", .bool(complete && source != 2)),
            ("source_status", .number(source)),
            ("findings", counts(findings)),
            ("notes", counts(notes)),
            (
                "rules",
                .array(
                    rules.map {
                        .object([
                            ("tool", .string($0.tool)), ("rule", .string($0.rule)), ("severity", .string($0.severity)),
                            ("findings", .number($0.findings)),
                        ])
                    }
                )
            ),
            ("unmeasured_tools", .array(unmeasured.map(JSON.string))),
            ("unmeasured", .number(unmeasured.count)),
            ("first_unmeasured", .string(Swift.String((reason.isEmpty ? first : reason).prefix(300)))),
            ("package_status", .number(package)),
            ("package_first", .string(Swift.String(packageFirst.prefix(300)))),
            ("seconds", .number(seconds)),
        ])
    }

    public static func excepted(
        name: Swift.String,
        sha: Swift.String,
        detail: Swift.String,
        package: Swift.Int,
        packageFirst: Swift.String
    ) -> JSON {
        .object([
            ("name", .string(name)), ("sha", .string(sha)), ("measured", .bool(false)), ("detail", .string(detail)),
            ("first_unmeasured", .string(detail)), ("package_status", .number(package)),
            ("package_first", .string(Swift.String(packageFirst.prefix(300)))),
        ])
    }

    public static func unfetched(name: Swift.String, sha: Swift.String) -> JSON {
        .object([("name", .string(name)), ("sha", .string(sha)), ("measured", .bool(false)), ("detail", .string("not fetched"))])
    }
}

extension Rule.Sweep.Lint {

    public static func == (lhs: Self, rhs: Self) -> Swift.Bool {
        lhs.findings.elementsEqual(rhs.findings) { $0 == $1 } && lhs.notes.elementsEqual(rhs.notes) { $0 == $1 }
            && lhs.rules == rhs.rules && lhs.unmeasured == rhs.unmeasured && lhs.measurements == rhs.measurements
            && lhs.reason == rhs.reason
    }
}

extension Rule.Sweep.Lint.Count {

    public static func == (lhs: Self, rhs: Self) -> Swift.Bool {
        lhs.tool == rhs.tool && lhs.rule == rhs.rule && lhs.severity == rhs.severity
    }

    public func hash(into hasher: inout Swift.Hasher) {
        hasher.combine(tool)
        hasher.combine(rule)
        hasher.combine(severity)
    }
}
