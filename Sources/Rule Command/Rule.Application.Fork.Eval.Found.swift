#if Command
    import Rule
    import Rule_Fork

    extension Rule.Application.Fork.Eval {
        struct Found: Sendable {
            var measures: [Rule::Rule.Fork.Eval.Measure] = []
            var unmeasured: [Rule::Rule.Fork.Eval.Unmeasured] = []
        }
    }

    extension Rule.Application.Fork.Eval.Found {
        typealias Outcome = Swift.Result<Rule::Rule.Fork.Eval.Amounts, Rule::Rule.Error>

        init(_ outcomes: [(suite: Swift.String, before: Outcome, after: Outcome)]) {
            self.init()
            var before: [Swift.String: Rule::Rule.Fork.Eval.Amounts] = [:]
            var after: [Swift.String: Rule::Rule.Fork.Eval.Amounts] = [:]
            for outcome in outcomes {
                switch (outcome.before, outcome.after) {
                case (.success(let first), .success(let last)): (before[outcome.suite], after[outcome.suite]) = (first, last)
                case (.failure(let error), _): unmeasured.append(.init(suite: outcome.suite, reason: "in the original: \(error)"))
                case (_, .failure(let error)): unmeasured.append(.init(suite: outcome.suite, reason: "in the fork: \(error)"))
                }
            }
            measures = Rule::Rule.Fork.Eval.Measure.all(before: before, after: after)
        }

        mutating func add(_ other: Self) {
            measures += other.measures
            unmeasured += other.unmeasured
        }
    }
#endif
