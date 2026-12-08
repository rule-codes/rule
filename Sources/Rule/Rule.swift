public enum Rule {}

extension Rule {
    /// The one GitHub organization that holds the fleet. What each repository in it is, its class, is census's, in
    /// rule.codes' inventory (`Rule.Inventory`).
    public static let organization: Swift.String = "rule-codes"
}
