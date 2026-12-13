package import Rule

import struct Swift.String

extension Rule.CI.Validation {
    package enum Registry {

    }
}

extension Rule.CI.Validation.Registry {
    package static let validators: [any Rule.CI.Validation.Validator] = [
        Rule.CI.Validation.Readme()
    ]

    package static func validator(for rule: Rule.CI.Validation.Code) -> (any Rule.CI.Validation.Validator)? {
        validators.first { $0.rules.contains(rule) }
    }

    package static var rules: [Rule.CI.Validation.Code] {
        validators.flatMap(\.rules).sorted()
    }

    // swift-linter:disable:next raw concept
    // REASON: a fixture directory's name, the rule identifier lower-cased and matched case-insensitively against Rule.rawValue: a name, not a location, so File.Directory and File.Path misdescribe it.
    package static func rule(forCorpusDirectory directory: String) -> Rule.CI.Validation.Code? {
        rules.first { $0.description.lowercased() == directory.lowercased() }
    }
}
