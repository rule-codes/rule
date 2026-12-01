import Byte
import FIPS_180_4
import Institute_Model
import Testing

@testable import Institute_Planner

enum `Institute.Planner.Linter Tests` {}

extension `Institute.Planner.Linter Tests` {
    @Suite struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
    }
}

extension `Institute.Planner.Linter Tests`.Test.Unit {
    @Test(arguments: Institute.Planner.Platform.allCases)
    func `a planner finds the linter runner of its own publication by its own digest`(
        platform: Institute.Planner.Platform
    ) throws {
        var fixture = Institute.Planner.Fixture()
        fixture.publish(Institute.Planner.Fixture.current, run: "100")
        fixture.publish(Institute.Planner.Fixture.candidate, run: "200")
        let release = fixture.release
        let planner = try release.publication(run: "200").row(for: platform).binary

        let linter = try release.linter(of: planner, on: platform)

        let expected = Institute.Planner.Fixture.linter(platform, revision: Institute.Planner.Fixture.candidate)
        #expect(linter.digest.hex == expected)
        #expect(linter.name == "institute-linter-runner-\(platform.rawValue)-\(expected)")
    }
}

extension `Institute.Planner.Linter Tests`.Test.`Edge Case` {
    @Test func `a planner no publication built a runner beside has no linter runner`() {
        let fixture = Institute.Planner.Fixture()
        let unpublished = Institute.Planner.digest(of: [Byte](utf8: "a development build\n"))
        #expect(throws: Institute.Planner.Error.self) {
            try fixture.release.linter(of: unpublished, on: .macos)
        }
    }

    @Test func `a LINTER asset that is not one digest is refused`() throws {
        var fixture = Institute.Planner.Fixture()
        fixture.publish(Institute.Planner.Fixture.candidate, run: "200")
        let planner = try fixture.release.publication(run: "200").row(for: .linux).binary
        let name = Institute.Planner.Linter.asset(of: planner, on: .linux)
        fixture.assets[name] = (fixture.assets[name] ?? []) + (fixture.assets[name] ?? [])
        #expect(throws: Institute.Planner.Error.self) {
            try fixture.release.linter(of: planner, on: .linux)
        }
    }
}
