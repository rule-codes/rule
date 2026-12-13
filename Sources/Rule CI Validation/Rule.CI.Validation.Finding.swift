package import GitHub
package import Rule

import struct Swift.String

extension Rule.CI.Validation {
    package struct Finding: Sendable, Equatable, Comparable {
        package let repository: GitHub::GitHub.Repository.Slug
        package let rule: Code
        package let message: String

        package init(repository: GitHub::GitHub.Repository.Slug, rule: Code, message: String) {
            self.repository = repository
            self.rule = rule
            self.message = message
        }
    }
}

extension Rule.CI.Validation.Finding {

    package var tsv: String {
        var flattened = ""
        flattened.reserveCapacity(message.count)
        for character in message {
            flattened.append(character == "\t" || character == "\n" ? " " : character)
        }
        return "\(repository)\t\(rule)\t\(flattened)"
    }

    package static func < (lhs: Self, rhs: Self) -> Bool { lhs.tsv < rhs.tsv }
}
