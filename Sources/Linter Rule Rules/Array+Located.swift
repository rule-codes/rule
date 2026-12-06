internal import Rule_Linter_Rule_Allocation
internal import Rule_Linter_Rule_Architecture
internal import Rule_Linter_Rule_Manifest
internal import Rule_Linter_Rule_Naming
internal import Rule_Linter_Rule_Platform
public import Rule_Model
public import Lint

extension Array where Element == Lint.Rule.Configuration {
    /// These rules for `repository`, and for a repository that is public (`published`) or not.
    public func located(in repository: Rule.Repository.Coordinate?, public published: Swift.Bool = true) -> Self {
        let located: [Lint.Rule.ID: Lint.Rule] = [
            Lint.Rule.`agpl license`.id: .`agpl license`(public: published),
            Lint.Rule.`commercial license`.id: .`commercial license`(public: published),
            Lint.Rule.`upward layer edge`.id: .`upward layer edge`(in: repository),
            Lint.Rule.`libc import in composition`.id: .`libc import in composition`(in: repository),
            Lint.Rule.`top level type owner`.id: .`top level type owner`(in: repository),
            Lint.Rule.`claimed path owner`.id: .`claimed path owner`(in: repository),
            Lint.Rule.`capability before noun`.id: .`capability before noun`(in: repository),
            Lint.Rule.`cross package type splice`.id: .`cross package type splice`(in: repository),
            Lint.Rule.`transform then reduce`.id: .`transform then reduce`(in: repository),
            Lint.Rule.`sort then extreme`.id: .`sort then extreme`(in: repository),
            Lint.Rule.`array of literal count`.id: .`array of literal count`(in: repository),
            Lint.Rule.`array of utf8 view`.id: .`array of utf8 view`(in: repository),
            Lint.Rule.`transform then join`.id: .`transform then join`(in: repository),
            Lint.Rule.`append loop without reserve`.id: .`append loop without reserve`(in: repository),
            Lint.Rule.`split then pick`.id: .`split then pick`(in: repository),
        ]
        return map { configuration in
            guard let rule = located[configuration.rule.id] else { return configuration }
            return Lint.Rule.Configuration(
                rule: rule.`skipping deprecated`,
                mode: configuration.mode,
                severity: configuration.severity
            )
        }
    }
}
