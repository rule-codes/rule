public import GitHub_Standard
public import Institute_Model
import JSON

import struct Swift.String

extension Institute.GitHub {
    /// What a repository's commits and workflow runs say about its past,
    /// read through the `gh api` transport.
    public enum History {}
}

extension Institute.GitHub.History {
    /// The head commit of the newest finished workflow run on `branch` in
    /// which a job whose name ends in `job` succeeded, among the newest 20
    /// runs; `nil` when none of them has one.
    public static func passed(
        job: Swift.String,
        repository: GitHub_Standard::GitHub.Repository.Slug,
        branch: Swift.String
    ) throws(Institute.GitHub.Release.Error) -> Swift.String? {
        let listing = "/repos/\(repository)/actions/runs?branch=\(branch)&status=completed&per_page=20"
        guard let runs = (try Institute.GitHub.Release.object(listing)["workflow_runs"] as JSON?)?.array else {
            throw .malformed("\(listing) lists no workflow_runs array")
        }
        for run in runs {
            guard let identifier = Swift.Int(run["id"]), let head = Swift.String(run["head_sha"] as JSON?) else {
                throw .malformed("\(listing) lists a run without an id and a head_sha")
            }
            let path = "/repos/\(repository)/actions/runs/\(identifier)/jobs?per_page=100"
            guard let jobs = (try Institute.GitHub.Release.object(path)["jobs"] as JSON?)?.array else {
                throw .malformed("\(path) lists no jobs array")
            }
            let succeeded = jobs.contains { entry in
                Swift.String(entry["name"] as JSON?)?.hasSuffix(job) == true
                    && Swift.String(entry["conclusion"] as JSON?) == "success"
            }
            if succeeded { return head }
        }
        return nil
    }

    /// The first parent of `revision` in `repository`; `nil` for a commit
    /// that has none.
    public static func parent(
        of revision: Swift.String,
        repository: GitHub_Standard::GitHub.Repository.Slug
    ) throws(Institute.GitHub.Release.Error) -> Swift.String? {
        let path = "/repos/\(repository)/commits/\(revision)"
        guard let parents = (try Institute.GitHub.Release.object(path)["parents"] as JSON?)?.array else {
            throw .malformed("\(path) lists no parents array")
        }
        guard let first = parents.first else { return nil }
        guard let parent = Swift.String(first["sha"] as JSON?) else {
            throw .malformed("\(path) lists a parent without a sha")
        }
        return parent
    }
}
