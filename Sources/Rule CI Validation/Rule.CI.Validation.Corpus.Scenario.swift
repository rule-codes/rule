package import GitHub
package import Rule
import Tagged
import struct Swift.String

extension Rule.CI.Validation.Corpus {
    package struct Scenario: Sendable, Equatable {
        // swift-linter:disable:next raw concept
        // REASON: a fixture directory's name, the rule identifier lower-cased: a name, not a location, so File.Directory and File.Path misdescribe it, and Rule holds the registered spelling, not this one.
        package let directory: String
        package let expectation: Expectation
        package let name: String
        package let root: String
    }
}

extension Rule.CI.Validation.Corpus.Scenario {
    package var repository: GitHub::GitHub.Repository.Slug { .init(owner: "rule-codes-test", name: .init(_unchecked: name)) }

    package var subject: Rule.CI.Validation.Subject {
        Rule.CI.Validation.Subject(repository: repository, root: root)
    }
}
