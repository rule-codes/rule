#if Command
    package import Rule

    extension Rule.Limits {
        package enum Verdict: Hashable, Sendable {
            case slow(Swift.Duration)
            case waits(wall: Swift.Duration, processor: Swift.Duration)
        }
    }

    extension Rule.Limits.Verdict {
        package init?(_ reruns: [Rule.Limits.Cost]) {
            guard let wall = reruns.map(\.wall).min(), let processor = reruns.map(\.processor).min(), wall >= Rule.Limits.test else { return nil }
            if processor > Rule.Limits.test {
                self = .slow(processor)
            } else if processor < Rule.Limits.test / 2 {
                self = .waits(wall: wall, processor: processor)
            } else {
                return nil
            }
        }
    }
#endif
