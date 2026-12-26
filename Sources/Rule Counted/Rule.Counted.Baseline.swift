#if Command
    package import Git
    package import Rule

    extension Rule.Counted {
        package struct Baseline: Hashable {
            package var commit: Git::Git.Object.ID?
            package var counts: [Call: Swift.Int]
            package var reasons: [Call: Swift.String]
            package var unavailable: Swift.String?

            package init(
                commit: Git::Git.Object.ID?,
                counts: [Call: Swift.Int] = [:],
                reasons: [Call: Swift.String] = [:],
                unavailable: Swift.String? = nil
            ) {
                self.commit = commit
                self.counts = counts
                self.reasons = reasons
                self.unavailable = unavailable
            }
        }
    }

    extension Rule.Counted.Baseline {
        package func original(of call: Call) -> Rule.Counted.Original {
            if let unavailable { return .uncounted(unavailable) }
            if let count = counts[call] { return .counted(count) }
            if let reason = reasons[call] { return .uncounted(reason) }
            return .lacks
        }
    }
#endif
