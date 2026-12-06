public enum Rule {}

extension Rule {
    /// The one GitHub organization that holds the fleet. Each repository in it states its own layer with `layer:` in
    /// its `.github/metadata.yaml`.
    public static let organization: Swift.String = "rule-codes"
}
