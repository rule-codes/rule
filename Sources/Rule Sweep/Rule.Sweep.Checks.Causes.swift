internal import JSON
internal import Rule
internal import Rule_Counted

extension Rule.Sweep.Checks {
    struct Causes {
        var hand: [Swift.String] = []
        var reasons: [Swift.String: Swift.Int] = [:]

        init(_ lines: [JSON]) {
            for line in lines where !Swift.String(line["declaration"]).isEmpty {
                let reason = Swift.String(line["reason"])
                guard reason != Rule.Counted.Refusal.same else { continue }
                let cause = Rule.Counted.Refusal.Cause(rawValue: Swift.String(line["cause"])) ?? .init(reason: reason)
                switch cause {
                case .hand: hand.append(Swift.String(line["declaration"]))
                case .tool: reasons[reason, default: 0] += 1
                }
            }
        }
    }
}

extension Rule.Sweep.Checks.Causes {
    var failed: Swift.Int { reasons.values.reduce(0, +) }

    var text: Swift.String { reasons.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ") }
}
