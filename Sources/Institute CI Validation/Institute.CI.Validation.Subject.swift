public import GitHub_Standard
public import Institute_CI_Model
public import Institute_Model

import struct Swift.String

extension Institute.CI.Validation {
    /// The repository a rule is asked about: its reporting name and its
    /// checked-out root.
    ///
    /// `repository` is the `owner/name` string findings cite; `root` is
    /// where the bytes are. They are separate because they diverge in
    /// every real invocation — a sweep checks out `swift-primitives/…`
    /// into a scratch path, and the fixture corpus reports
    /// `swift-institute-test/<fixture>` for a directory under `tests/`.
    public struct Subject: Sendable, Equatable {
        public let repository: GitHub_Standard::GitHub.Repository.Slug
        public let root: String

        public init(repository: GitHub_Standard::GitHub.Repository.Slug, root: String) {
            self.repository = repository
            self.root = root
        }

        /// A path inside the subject.
        public func path(_ relative: String) -> String {
            relative.isEmpty ? root : "\(root)/\(relative)"
        }

        /// The text of a file inside the subject, or `nil` when it does
        /// not exist.
        ///
        /// Absence is `nil`, not a defect: "this repository has no
        /// `.gitignore`" is a question rules legitimately ask. A file
        /// that exists and cannot be decoded *is* a defect.
        public func text(at relative: String) throws(EnvironmentDefect) -> String? {
            let path = path(relative)
            guard Institute.CI.Validation.exists(path) else { return nil }
            guard let text = Institute.CI.Validation.text(at: path) else {
                throw EnvironmentDefect.unreadableFile(path: path)
            }
            return text
        }
    }
}
