public import GitHub
public import Rule

import struct Swift.String

extension Rule.CI.Validation {
    public struct Finding: Sendable, Equatable, Comparable {
        public let repository: GitHub::GitHub.Repository.Slug
        public let rule: Code
        public let message: String

        public init(repository: GitHub::GitHub.Repository.Slug, rule: Code, message: String) {
            self.repository = repository
            self.rule = rule
            self.message = message
        }
    }
}

extension Rule.CI.Validation.Finding {

    public var tsv: String {
        var flattened = ""
        flattened.reserveCapacity(message.count)
        for character in message {
            flattened.append(character == "\t" || character == "\n" ? " " : character)
        }
        return "\(repository)\t\(rule)\t\(flattened)"
    }

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.tsv < rhs.tsv }
}
