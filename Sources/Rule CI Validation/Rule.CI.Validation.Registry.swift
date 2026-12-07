public import Rule_CI_Model
public import Rule_Model

import struct Swift.String

extension Rule.CI.Validation {
    /// Rule identifier → validator.
    ///
    /// The one registry of the validators `package validate` runs, so a rule cannot be
    /// registered against one spelling and reported under another, and
    /// no rule has two owners.
    ///
    /// A validator declares its own rules and the index is derived.
    /// Adding a validator means adding one line to `validators` and
    /// nothing else. Keep the list sorted by type name to make the
    /// conflict resolution mechanical.
    public enum Registry {

    }
}

extension Rule.CI.Validation.Registry {
    public static let validators: [any Rule.CI.Validation.Validator] = [
        Rule.CI.Validation.Readme()
    ]

    /// The validator authoritative for a rule, or `nil` when the rule
    /// has no owner.
    public static func validator(for rule: Rule.CI.Validation.Rule) -> (any Rule.CI.Validation.Validator)? {
        validators.first { $0.rules.contains(rule) }
    }

    /// Every registered rule, sorted.
    public static var rules: [Rule.CI.Validation.Rule] {
        validators.flatMap(\.rules).sorted()
    }

    // swift-linter:disable:next raw concept
    // REASON: a fixture directory's name, the rule identifier lower-cased and matched case-insensitively against Rule.rawValue: a name, not a location, so File.Directory and File.Path misdescribe it.
    /// The rule a fixture-corpus directory names.
    ///
    /// The corpus spells identifiers in lower case (`ci-105`,
    /// `gh-ignore-001`, `skill-frontmatter`) while findings cite the
    /// registered spelling. Case-insensitive matching against the
    /// registry replaces the hand-maintained `prefix_for` table, so
    /// the two spellings cannot drift apart.
    public static func rule(forCorpusDirectory directory: String) -> Rule.CI.Validation.Rule? {
        rules.first { $0.description.lowercased() == directory.lowercased() }
    }
}
