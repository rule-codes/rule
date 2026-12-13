package import GitHub
package import JSON
internal import Rule

extension Rule.Sweep {
    package struct Settings: Swift.Sendable, Swift.Equatable {
        package var main: Swift.Bool
        package var tags: Swift.Bool
        package var reporting: Swift.Bool
        package var scanning: Swift.Bool

        package init(main: Swift.Bool, tags: Swift.Bool, reporting: Swift.Bool, scanning: Swift.Bool) {
            self.main = main
            self.tags = tags
            self.reporting = reporting
            self.scanning = scanning
        }
    }
}

extension Rule.Sweep.Settings {
    package init(
        rules: [GitHub.Ruleset.Rule],
        rulesets: [GitHub.Ruleset],
        reporting: GitHub.Repository.Reporting,
        security: GitHub.Repository.Security?
    ) {
        let types = Swift.Set(rules.map(\.type))
        self.init(
            main: types.contains("deletion") && types.contains("non_fast_forward"),
            tags: rulesets.contains { $0.target == "tag" && $0.enforcement == "active" },
            reporting: reporting.isEnabled,
            scanning: security?.isScanning ?? false
        )
    }

    package var missing: [Swift.String] {
        var missing: [Swift.String] = []
        if !main { missing.append("main is not protected") }
        if !tags { missing.append("tags are not protected") }
        if !reporting { missing.append("private vulnerability reporting is off") }
        if !scanning { missing.append("secret scanning is off") }
        return missing
    }

    package func line(name: Swift.String, sha: Swift.String) -> JSON {
        let missing = self.missing
        return .object([
            ("name", .string(name)), ("sha", .string(sha)), ("state", .string(missing.isEmpty ? "green" : "red")),
            ("detail", .string(missing.isEmpty ? "main and tags protected, private vulnerability reporting and secret scanning on" : missing.joined(separator: ", "))),
            ("main", .bool(main)), ("tags", .bool(tags)), ("reporting", .bool(reporting)), ("scanning", .bool(scanning)),
        ])
    }

    package static func slice(_ names: [Swift.String], number slice: Swift.Int, of slices: Swift.Int) -> [Swift.String] {
        guard slices > 1 else { return names.sorted() }
        let start = ((slice % slices) + slices) % slices
        return names.sorted().enumerated().filter { $0.offset % slices == start }.map(\.element)
    }
}
