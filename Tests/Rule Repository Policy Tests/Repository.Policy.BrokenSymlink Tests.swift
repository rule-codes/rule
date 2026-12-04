public import Rule_Model
import Rule_Repository_Policy
import Testing

@Suite
struct `Repository Policy BrokenSymlink Tests` {
    @Test
    func `only missing targets are findings`() throws {
        let root = BrokenSymlinkFixture()
        try root.createDirectory()
        defer { root.remove() }

        #expect(root.createEmptyTarget())
        try root.linkLiveToTarget()
        try root.linkBrokenToMissing()

        let findings = try Rule.Repository.Policy.BrokenSymlink.findings(at: root.path)

        #expect(findings.map { "\($0.path)" } == ["broken"])
    }
}
