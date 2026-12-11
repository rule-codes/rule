public import JSON
public import Rule

extension Rule.Sweep {
    public struct Settings: Swift.Sendable, Swift.Equatable {
        public var main: Swift.Bool
        public var tags: Swift.Bool
        public var reporting: Swift.Bool
        public var scanning: Swift.Bool

        public init(main: Swift.Bool, tags: Swift.Bool, reporting: Swift.Bool, scanning: Swift.Bool) {
            self.main = main
            self.tags = tags
            self.reporting = reporting
            self.scanning = scanning
        }
    }
}

extension Rule.Sweep.Settings {
    public init?(rules: JSON, rulesets: JSON, reporting: JSON, repository: JSON) {
        guard
            let rules = rules.array,
            let rulesets = rulesets.array,
            let enabled = Swift.Bool(reporting["enabled"]),
            repository.isObject
        else { return nil }
        let types = Swift.Set(rules.map { Swift.String($0["type"]) })
        self.init(
            main: types.contains("deletion") && types.contains("non_fast_forward"),
            tags: rulesets.contains { Swift.String($0["target"]) == "tag" && Swift.String($0["enforcement"]) == "active" },
            reporting: enabled,
            scanning: Swift.String(repository["security_and_analysis"]["secret_scanning"]["status"]) == "enabled"
        )
    }

    public var missing: [Swift.String] {
        var missing: [Swift.String] = []
        if !main { missing.append("main is not protected") }
        if !tags { missing.append("tags are not protected") }
        if !reporting { missing.append("private vulnerability reporting is off") }
        if !scanning { missing.append("secret scanning is off") }
        return missing
    }

    public func line(name: Swift.String, sha: Swift.String) -> JSON {
        let missing = self.missing
        return .object([
            ("name", .string(name)), ("sha", .string(sha)), ("state", .string(missing.isEmpty ? "green" : "red")),
            ("detail", .string(missing.isEmpty ? "main and tags protected, private vulnerability reporting and secret scanning on" : missing.joined(separator: ", "))),
            ("main", .bool(main)), ("tags", .bool(tags)), ("reporting", .bool(reporting)), ("scanning", .bool(scanning)),
        ])
    }

    public static func slice(_ names: [Swift.String], number slice: Swift.Int, of slices: Swift.Int) -> [Swift.String] {
        guard slices > 1 else { return names.sorted() }
        let start = ((slice % slices) + slices) % slices
        return names.sorted().enumerated().filter { $0.offset % slices == start }.map(\.element)
    }
}
