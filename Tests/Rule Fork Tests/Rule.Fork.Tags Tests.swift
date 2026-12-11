import Process
import Rule
import Testing

@testable import Rule_Fork

@Suite struct `Rule.Fork.Tags Tests` {
    typealias Tags = Rule.Fork.Tags

    static func scratch() throws -> Swift.String {
        let output = try Process.Spawn.run(.init(executable: "mktemp", arguments: ["-d"], stdout: .pipe, stderr: .pipe))
        return line(Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self))
    }

    static func line(_ text: Swift.String) -> Swift.String {
        var text = text
        while text.hasSuffix("\n") { text.removeLast() }
        return text
    }

    static func commit(_ message: Swift.String, in repository: Swift.String) throws -> Swift.String {
        try Tags.git(
            [
                "-C", repository, "-c", "user.name=fixture", "-c", "user.email=fixture@example.com",
                "commit", "--quiet", "--allow-empty", "-m", message,
            ],
            as: "commit in \(repository)"
        )
        return line(try Tags.git(["-C", repository, "rev-parse", "HEAD"], as: "read HEAD"))
    }

    static func fixture() throws -> (upstream: Swift.String, fork: Swift.String, work: Swift.String, upstreamCommit: Swift.String, forkCommit: Swift.String) {
        let root = try scratch()
        let upstream = "\(root)/upstream"
        let fork = "\(root)/fork"
        try Tags.git(["init", "--quiet", "-b", "main", upstream], as: "make the upstream")
        let first = try commit("upstream one", in: upstream)
        try Tags.git(["-C", upstream, "tag", "1.0.0"], as: "tag the upstream")
        _ = try commit("upstream two", in: upstream)
        try Tags.git(["-C", upstream, "tag", "1.1.0"], as: "tag the upstream")
        try Tags.git(["init", "--quiet", "-b", "main", fork], as: "make the fork")
        let own = try commit("fork one", in: fork)
        try Tags.git(["-C", fork, "tag", "-a", "-m", "own", "1.1.0"], as: "tag the fork")
        try Tags.git(["-C", fork, "fetch", "--quiet", "--no-tags", upstream, "main:upstream-main"], as: "fetch the upstream")
        return (upstream, fork, "\(root)/work", first, own)
    }

    @Test func `a tag on the fork's own history gives no finding`() throws {
        let fixture = try Self.fixture()
        let tags = try Tags(fork: fixture.fork, upstream: fixture.upstream, work: fixture.work)
        #expect(tags.tags == [Rule.Fork.Tag(name: "1.1.0", commit: fixture.forkCommit)])
        #expect(tags.findings.isEmpty)
    }

    @Test func `a tag on an upstream commit gives a finding that names the tag and the commit`() throws {
        let fixture = try Self.fixture()
        try Tags.git(["-C", fixture.fork, "tag", "1.0.0", fixture.upstreamCommit], as: "tag an upstream commit")
        let tags = try Tags(fork: fixture.fork, upstream: fixture.upstream, work: fixture.work)
        let finding = Rule.Fork.Tag(name: "1.0.0", commit: fixture.upstreamCommit)
        #expect(tags.findings == [finding])
        #expect(tags.message(finding).contains("1.0.0"))
        #expect(tags.message(finding).contains(fixture.upstreamCommit))
        #expect(tags.report.hasSuffix("2 tags, 1 on the history of \(fixture.upstream)"))
    }

    @Test func `a fork without tags gives no finding`() throws {
        let root = try Self.scratch()
        try Tags.git(["init", "--quiet", "-b", "main", "\(root)/upstream"], as: "make the upstream")
        _ = try Self.commit("one", in: "\(root)/upstream")
        try Tags.git(["init", "--quiet", "-b", "main", "\(root)/fork"], as: "make the fork")
        _ = try Self.commit("own", in: "\(root)/fork")
        let tags = try Tags(fork: "\(root)/fork", upstream: "\(root)/upstream", work: "\(root)/work")
        #expect(tags.tags.isEmpty)
        #expect(tags.findings.isEmpty)
    }
}
