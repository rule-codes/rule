#if Command
    internal import Rule
    internal import Rule_Counted
    internal import Sweep

    extension Rule.Sweep.Checks {
        struct Causes {
            var hand: [Swift.String] = []
            var reasons: [Swift.String: Swift.Int] = [:]
            var written = 0

            init(_ lines: [Sweep::Sweep.Allocations.Line]) {
                for case .uncounted(let line) in lines where line.reason != Rule.Counted.Refusal.same {
                    let cause = Rule.Counted.Refusal.Cause(rawValue: line.cause) ?? .init(reason: line.reason)
                    switch cause {
                    case .hand: hand.append(line.declaration)
                    case .tool: reasons[line.reason, default: 0] += 1
                    case .written: written += 1
                    }
                }
            }
        }
    }

    extension Rule.Sweep.Checks.Causes {
        var failed: Swift.Int { reasons.values.reduce(0, +) }

        var text: Swift.String { reasons.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ") }
    }
#endif
