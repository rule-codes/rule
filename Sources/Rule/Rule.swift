public enum Rule {}

extension Rule {
    /// The one GitHub organization that holds the fleet. Each repository in it states what it is with `class:` in its
    /// `.github/metadata.yaml`.
    public static let organization: Swift.String = "rule-codes"
}
