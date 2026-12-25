#if Command
    package import File_System
    package import Rule
    import Tagged
    import struct Swift.String

    extension Rule.CI.Validation.Corpus {
        package struct Scenario: Sendable, Equatable {
            package let directory: File.Path.Component
            package let expectation: Expectation
            package let name: Swift.String
            package let root: Swift.String
        }
    }

    extension Rule.CI.Validation.Corpus.Scenario {
        package var repository: Rule::Rule.Repository.Slug { .init(owner: "rule-codes-test", name: name) }

        package var subject: Rule.CI.Validation.Subject {
            Rule.CI.Validation.Subject(repository: repository, root: root)
        }
    }
#endif
