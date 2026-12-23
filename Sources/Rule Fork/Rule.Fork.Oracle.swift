#if Command
    package import Rule
    package import Rule_Sweep

    extension Rule.Fork {
        package enum Oracle {}
    }

    extension Rule.Fork.Oracle {
        package static func gaps(targets upstream: [Swift.String], declared fork: [Swift.String]) -> [Gap] {
            upstream.filter { !fork.contains($0) }.sorted().map { name in
                Gap(kind: .target, symbol: name, message: "the fork's manifest declares no test target \(name)")
            }
        }

        package static func gaps(failures: [Rule.Sweep.XUnit.Failure]) -> [Gap] {
            failures.map { failure in
                Gap(kind: .test, symbol: "\(failure.suite).\(failure.name)", message: failure.message)
            }
        }

        package static func gaps(
            failures: [Rule.Sweep.XUnit.Failure],
            upstream: [Rule.Sweep.XUnit.Failure]
        ) -> (fork: [Gap], upstream: [Gap]) {
            let theirs = Swift.Set(upstream.map { "\($0.suite).\($0.name)" })
            let all = Self.gaps(failures: failures)
            return (all.filter { !theirs.contains($0.symbol) }, all.filter { theirs.contains($0.symbol) })
        }
    }
#endif
