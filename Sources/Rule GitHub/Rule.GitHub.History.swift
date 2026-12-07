public import GitHub
import JSON
public import Rule_Model

import struct Swift.String

extension Rule.GitHub {
    /// What a repository's commits say about its past,
    /// read through the `gh api` transport.
    public enum History {}
}

extension Rule.GitHub.History {
    /// The first parent of `revision` in `repository`; `nil` for a commit
    /// that has none.
    public static func parent(
        of revision: Swift.String,
        repository: GitHub::GitHub.Repository.Slug
    ) throws(Rule.GitHub.Release.Error) -> Swift.String? {
        let path = "/repos/\(repository)/commits/\(revision)"
        guard let parents = (try Rule.GitHub.Release.object(path)["parents"] as JSON?)?.array else {
            throw .malformed("\(path) lists no parents array")
        }
        guard let first = parents.first else { return nil }
        guard let parent = Swift.String(first["sha"] as JSON?) else {
            throw .malformed("\(path) lists a parent without a sha")
        }
        return parent
    }
}
