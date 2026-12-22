import JSON
import Rule
import Testing

@testable import Rule_Command

@Suite struct `Rule.Application.Errors Tests` {
    typealias Found = Rule.Application.Errors.Found

    static func targets() throws -> [Rule.Application.Errors.Target] {
        Rule.Application.Errors.Target.ordered(
            try JSON.parse(
                """
                {"targets": [
                {"name": "High Tests", "type": "test", "dependencies": [{"byName": ["High", null]}]},
                {"name": "High", "type": "regular", "dependencies": [{"byName": ["Low", null]}, {"product": ["Other", "other", null, null]}]},
                {"name": "Low", "type": "regular", "dependencies": []},
                {"name": "Side", "type": "regular", "dependencies": []},
                {"name": "Free", "type": "regular", "dependencies": []},
                {"name": "Free Tests", "type": "test", "dependencies": [{"target": ["Free", null]}]},
                {"name": "Tool", "type": "plugin", "dependencies": []}
                ]}
                """
            )
        )
    }

    @Test func `each target comes after the ones below it, and a plugin is left out`() throws {
        #expect(try Self.targets().map(\.name) == ["Low", "Side", "Free", "High", "Free Tests", "High Tests"])
    }

    @Test func `errors in two targets and in a test target are named in one run, and what stands on a broken target is not judged`() async throws {
        let low = "2\t\u{1B}[1m/p/Sources/Low/Low.swift:1:28: \u{1B}[0m\u{1B}[0;1;31merror: \u{1B}[0m\u{1B}[1mcannot convert return expression"
        let side = "error: /p/Sources/Side/Side.swift:1:8 unable to resolve module dependency: 'Missing'\nerror: SwiftDriver Side normal arm64 failed"
        let tests = "/p/Tests/Free Tests/Free Tests.swift:3:34: error: cannot convert value of type 'Int'"
        var asked: [Swift.String?] = []
        let found = try await Found(try Self.targets(), root: "/p") { target throws(Rule::Rule.Error) in
            asked.append(target)
            switch target {
            case nil: return (1, "0\t[1 / 9] Other\n7\t[4 / 9] Low\n8\t\(side)")
            case "Low": return (1, "\(low)\n\(low)")
            case "Side": return (1, side)
            case "Free Tests": return (1, tests)
            default: return (0, "")
            }
        }
        #expect(asked == [nil, "Low", "Side", "Free", "Free Tests"])
        #expect(
            found.lines == [
                "Sources/Low/Low.swift:1:28: cannot convert return expression",
                "Sources/Side/Side.swift:1:8: unable to resolve module dependency: 'Missing'",
                "Tests/Free Tests/Free Tests.swift:3:34: cannot convert value of type 'Int'",
                "High: not judged, because Low below it does not compile",
                "High Tests: not judged, because High below it does not compile",
                "3 errors in 6 targets, 2 not judged, in 0 s, 7 s of them before the first target of the package",
            ]
        )
    }

    @Test func `a build that passes is not repeated, and one that fails without a named file is no clean one`() async throws {
        let clean = try await Found(try Self.targets(), root: "/p") { target throws(Rule::Rule.Error) in
            #expect(target == nil)
            return (0, "")
        }
        #expect(clean.isClean)
        let failed = try await Found(try Self.targets(), root: "/p") { target throws(Rule::Rule.Error) in (target == nil ? 1 : 0, "") }
        #expect(failed.errors == ["each target compiles by itself, and the build of all of them exited with 1"])
    }
}
