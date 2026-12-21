import Rule
import Testing

@testable import Rule_Command

@Suite struct `Rule.Application.Test Tests` {
    @Test func `a package with a test target is tested, one without is built, and the tests package is tested`() {
        let tested = Rule.Application.Test.steps(manifest: ".testTarget(name: \"A Tests\")", tests: true)
        #expect(tested.map(\.directory) == [".", ".", "Tests"])
        #expect(
            tested.map(\.arguments) == [
                ["--version"],
                ["test", "-c", "release", "--enable-all-traits"],
                ["test", "-c", "release", "--enable-all-traits"],
            ]
        )
        let built = Rule.Application.Test.steps(manifest: ".target(name: \"A\")", tests: false)
        #expect(built.map(\.arguments) == [["--version"], ["build", "-c", "release", "--enable-all-traits"]])
    }
}
