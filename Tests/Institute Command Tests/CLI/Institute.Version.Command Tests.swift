import Command
import Institute_Model
import Testing

@testable import Institute_Command
@testable import Institute_Version

/// Parses one argv through the typed router, exactly as `main.swift` does.
private func parse(
    _ argv: [Swift.String]
) throws -> Institute.Application.CLI {
    try Command.parse(Institute.Application.CLI.self, from: argv, initial: .install(.init()))
}

enum `Institute.Version.Command Tests` {}

extension `Institute.Version.Command Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
    }
}

extension `Institute.Version.Command Tests`.Test.Unit {
    @Test
    func `version tag parses backfill and dry run`() throws {
        guard case .version(.tag(let tag)) = try parse(["version", "tag", "--backfill", "--dry-run"]) else {
            Issue.record("expected version tag")
            return
        }
        #expect(tag.backfill)
        #expect(tag.dryRun)
    }
}
