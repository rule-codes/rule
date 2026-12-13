public import GitHub
public import Rule
import Tagged
import struct Swift.String

extension Rule.CI.Validation.Corpus {
    public struct Scenario: Sendable, Equatable {
        // swift-linter:disable:next raw concept
        // REASON: a fixture directory's name, the rule identifier lower-cased: a name, not a location, so File.Directory and File.Path misdescribe it, and Rule holds the registered spelling, not this one.
        public let directory: String
        public let expectation: Expectation
        public let name: String
        public let root: String
    }
}

extension Rule.CI.Validation.Corpus.Scenario {
    public var repository: GitHub::GitHub.Repository.Slug { .init(owner: "rule-codes-test", name: .init(_unchecked: name)) }

    public var subject: Rule.CI.Validation.Subject {
        Rule.CI.Validation.Subject(repository: repository, root: root)
    }
}
