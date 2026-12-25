#if Command
    import Rule
    import Rule_Repository_Policy
    import Testing

    @Suite struct `Repository.Policy.Baseline Tests` {
        private func row(_ kind: Swift.String, baseline: Swift.String?) throws -> Rule.Inventory.Row {
            .init(repository: try #require(Rule.Repository.Slug("rule-forks/kit")), kind: kind, baseline: baseline)
        }

        @Test
        func `a fork that states no baseline is a finding`() throws {
            #expect(Rule.Repository.Policy.Baseline.finding(in: try row("fork", baseline: nil)) != nil)
            #expect(Rule.Repository.Policy.Baseline.finding(in: try row("fork", baseline: "")) != nil)
        }

        @Test
        func `a fork with its baseline, and a package that is no fork, give none`() throws {
            #expect(Rule.Repository.Policy.Baseline.finding(in: try row("fork", baseline: "82440fa0a8b1c381a6d1e8e0fc7bbba53ec63204")) == nil)
            #expect(Rule.Repository.Policy.Baseline.finding(in: try row("product", baseline: nil)) == nil)
        }
    }
#endif
