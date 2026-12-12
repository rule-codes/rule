public import GitHub
public import Rule

import struct Swift.String

extension Rule.CI.Validation {
    public struct Subject: Sendable, Equatable {
        public let repository: GitHub::GitHub.Repository.Slug
        public let root: String

        public init(repository: GitHub::GitHub.Repository.Slug, root: String) {
            self.repository = repository
            self.root = root
        }
    }
}

extension Rule.CI.Validation.Subject {

    public func path(_ relative: String) -> String {
        relative.isEmpty ? root : "\(root)/\(relative)"
    }

    public func text(at relative: String) throws(Rule.CI.Validation.Defect) -> String? {
        let path = path(relative)
        guard Rule::Rule.CI.Validation.exists(path) else { return nil }
        guard let text = Rule::Rule.CI.Validation.text(at: path) else {
            throw Rule.CI.Validation.Defect.unreadableFile(path: path)
        }
        return text
    }
}
