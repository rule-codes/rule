#if Command
    internal import Rule

    extension Rule.Counted.Refusal {
        package enum Cause: Swift.String, Sendable, Hashable {
            case hand = "count by hand"
            case tool = "tool failed"
            case written = "written call failed"
        }
    }

    extension Rule.Counted.Refusal.Cause {
        package init(reason: Swift.String) {
            let tool: Swift.Set<Swift.String> = [
                Rule.Counted.Refusal.unprinted, Rule.Counted.Refusal.refused, Rule.Counted.Refusal.stopped,
            ]
            let written: Swift.Set<Swift.String> = [Rule.Counted.Refusal.silent, Rule.Counted.Refusal.unbuilt]
            self = tool.contains(reason) ? .tool : written.contains(reason) ? .written : .hand
        }
    }

    extension Rule.Counted.Refusal.Cause: Swift.CustomStringConvertible {
        package var description: Swift.String { rawValue }
    }
#endif
