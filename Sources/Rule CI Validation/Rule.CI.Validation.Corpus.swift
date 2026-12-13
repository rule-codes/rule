internal import GitHub
package import Rule
import Tagged

import struct Swift.String

extension Rule.CI.Validation {
    package struct Corpus: Sendable {
        package let root: String

        package init(root: String) {
            self.root = root
        }
    }
}

extension Rule.CI.Validation.Corpus {
    internal func ruleDirectories(matching prefix: String = "") throws(Rule.CI.Validation.Defect) -> [String] {
        guard let names = Rule::Rule.CI.Validation.names(at: root) else {
            throw Rule.CI.Validation.Defect.unreadableSubject(root: root)
        }
        return
            names
            .filter { $0.hasPrefix(prefix) }
            .filter { isDirectory("\(root)/\($0)") }
            .sorted()
    }

    // swift-linter:disable:next raw concept
    // REASON: a fixture directory's name, the rule identifier lower-cased: a name, not a location, so File.Directory and File.Path misdescribe it, and Rule holds the registered spelling, not this one.
    package func scenarios(in directory: String) throws(Rule.CI.Validation.Defect) -> [Scenario] {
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
