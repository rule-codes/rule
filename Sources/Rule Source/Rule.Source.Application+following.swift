internal import Rule_Source_Policy
public import Source_Measurement

extension Rule.Source.Application {
    public static func following(
        _ measured: [Rule::Rule.Source.Measurement],
        root: Swift.String
    ) -> [Rule::Rule.Source.Measurement] {
        func place(_ finding: Rule::Rule.Source.Finding, rule: Swift.String) -> Swift.String {
            let location = finding.diagnostic.location
            let path = location.file.path ?? location.file.id
            let relative = path.hasPrefix(root) ? Swift.String(path.dropFirst(root.count)) : path
            return relative + "\u{0}" + "\(location.line.underlying)" + "\u{0}" + rule
        }
        let suppressed = Swift.Set(
            measured.filter { $0.engine.token == "swift-linter" }.flatMap(\.suppressions).map {
                place($0, rule: $0.rule.token)
            }
        )
        guard !suppressed.isEmpty else { return measured }
        return measured.map { measurement in
            guard measurement.engine.token == "swiftlint" else { return measurement }
            return measurement.suppressing { finding in
                guard let followed = Rule::Rule.Source.Policy.followedRules[finding.rule.token] else { return false }
                return suppressed.contains(place(finding, rule: followed))
            }
        }
    }
}
