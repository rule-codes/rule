public import GitHub
public import Rule
import Tagged

import struct Swift.String

extension Rule.CI.Validation {
    public struct Corpus: Sendable {
        public enum Expectation: String, Sendable, CaseIterable {
            case clean = "pass"
            case violating = "fail"
            case exempt = "edge"

            var expectsFindings: Bool { self == .violating }
        }

        public struct Scenario: Sendable, Equatable {
            // swift-linter:disable:next raw concept
            // REASON: a fixture directory's name, the rule identifier lower-cased: a name, not a location, so File.Directory and File.Path misdescribe it, and Rule holds the registered spelling, not this one.
            public let directory: String
            public let expectation: Expectation
            public let name: String
            public let root: String

            public var repository: GitHub::GitHub.Repository.Slug { .init(owner: "rule-codes-test", name: .init(_unchecked: name)) }

            public var subject: Subject {
                Subject(repository: repository, root: root)
            }
        }

        public let root: String

        public init(root: String) {
            self.root = root
        }

        public func ruleDirectories(matching prefix: String = "") throws(Defect) -> [String] {
            guard let names = Rule::Rule.CI.Validation.names(at: root) else {
                throw Defect.unreadableSubject(root: root)
            }
            return
                names
                .filter { $0.hasPrefix(prefix) }
                .filter { isDirectory("\(root)/\($0)") }
                .sorted()
        }

        // swift-linter:disable:next raw concept
        // REASON: a fixture directory's name, the rule identifier lower-cased: a name, not a location, so File.Directory and File.Path misdescribe it, and Rule holds the registered spelling, not this one.
        public func scenarios(in directory: String) throws(Defect) -> [Scenario] {
            var scenarios: [Scenario] = []
            for expectation in Expectation.allCases.sorted(by: { $0.directory < $1.directory }) {
                let path = "\(root)/\(directory)/\(expectation.directory)"
                guard isDirectory(path) else { continue }
                let names = (Rule::Rule.CI.Validation.names(at: path)) ?? []
                for name in names.sorted() where isDirectory("\(path)/\(name)") {
                    scenarios.append(
                        Scenario(
                            directory: directory,
                            expectation: expectation,
                            name: name,
                            root: "\(path)/\(name)"
                        )
                    )
                }
            }
            return scenarios
        }

        private func isDirectory(_ path: String) -> Bool {
            Rule::Rule.CI.Validation.isDirectory(path)
        }
    }
}

extension Rule.CI.Validation.Corpus.Expectation {
    var directory: String { rawValue }
}
