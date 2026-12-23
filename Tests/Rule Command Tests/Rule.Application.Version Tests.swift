#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Version {
        @Suite struct Test {
            static let newest = Swift.String(repeating: "c", count: 40)
            static let middle = Swift.String(repeating: "b", count: 40)
            static let oldest = Swift.String(repeating: "a", count: 40)

            static func lines(built: Swift.String, held: Swift.String? = nil) -> [Swift.String] {
                Rule.Application.Version.lines(
                    built: built,
                    head: newest,
                    asset: "rule-linux-x86_64",
                    commits: [newest, middle, oldest],
                    held: held
                )
            }

            @Test func `a rule at main's head says so`() {
                let lines = Self.lines(built: Self.newest)
                #expect(lines[0] == "rule \(Self.newest)")
                #expect(lines[1].hasSuffix("this rule is main's head"))
                #expect(lines[2].hasSuffix("this rule is that build"))
            }

            @Test func `a rule behind the release build counts the commits`() {
                let lines = Self.lines(built: Self.oldest)
                #expect(lines[1].hasSuffix("this rule is not main's head"))
                #expect(lines[2].hasSuffix("this rule is 2 commits behind it"))
            }

            @Test func `a rule that does not follow says why`() {
                let lines = Self.lines(built: Self.middle, held: "it runs in CI (CI=true)")
                #expect(lines[2].hasSuffix("this rule is 1 commit behind it"))
                #expect(lines[3] == "this rule does not follow main: it runs in CI (CI=true)")
            }

            @Test func `a rule from a .build folder does not follow`() {
                #expect(Rule.Application.Version.held(at: "/checkout/.build/release/rule") != nil)
            }
        }
    }
#endif
