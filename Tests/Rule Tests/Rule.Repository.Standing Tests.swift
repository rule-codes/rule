import GitHub
import Rule
import Testing

extension Rule.Repository.Standing {
    @Suite struct Test {
        @Test func `a row gives its class and that it is public`() {
            let standing = Rule.Repository.Standing(.init(repository: .init(owner: "rule-codes", name: "byte"), kind: "atom"), stated: "product")
            #expect(standing == .init(kind: "atom", published: true))
        }

        @Test func `no row is not public, of the class stated`() {
            #expect(Rule.Repository.Standing(nil, stated: "product") == .init(kind: "product", published: false))
        }

        @Test func `the runner reads the standing the lint hands it`() {
            let standing = Rule.Repository.Standing(kind: "product", published: false)
            let environment = standing.environment
            #expect(Rule.Repository.Standing(environment: { environment[$0] }) == standing)
        }

        @Test func `the runner reads a fork's upstream default traits, none included`() {
            for defaults: Swift.Set<Swift.String> in [["Clocks", "Foundation"], []] {
                let standing = Rule.Repository.Standing(kind: "fork", defaults: defaults)
                let environment = standing.environment
                #expect(Rule.Repository.Standing(environment: { environment[$0] }) == standing)
            }
        }

        @Test func `a runner told nothing lints as for a public repository`() {
            #expect(Rule.Repository.Standing(environment: { _ in nil }) == .init(kind: "", published: true))
        }
    }
}
