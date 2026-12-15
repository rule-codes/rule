public enum Rule {}

extension Rule {
    public static let organization: Swift.String = "rule-codes"

    public static let forks: Swift.String = "rule-forks"

    public static let organizations: [Swift.String] = [organization, "rule-interfaces", "rule-works", forks, "rule-law"]
}
