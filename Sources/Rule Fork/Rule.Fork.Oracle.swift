public import Rule
public import Rule_Sweep

extension Rule.Fork {
    public enum Oracle {}
}

extension Rule.Fork.Oracle {
    public static func gaps(targets upstream: [Swift.String], declared fork: [Swift.String]) -> [Gap] {
        upstream.filter { !fork.contains($0) }.sorted().map { name in
            Gap(kind: .target, symbol: name, message: "the fork's manifest declares no test target \(name)")
        }
    }

    public static func gaps(failures: [Rule.Sweep.XUnit.Failure]) -> [Gap] {
        failures.map { failure in
            Gap(kind: .test, symbol: "\(failure.suite).\(failure.name)", message: failure.message)
        }
    }

    public static func gaps(
        failures: [Rule.Sweep.XUnit.Failure],
        upstream: [Rule.Sweep.XUnit.Failure]
    ) -> (fork: [Gap], upstream: [Gap]) {
        let theirs = Swift.Set(upstream.map { "\($0.suite).\($0.name)" })
        let all = Self.gaps(failures: failures)
        return (all.filter { !theirs.contains($0.symbol) }, all.filter { theirs.contains($0.symbol) })
    }
}
