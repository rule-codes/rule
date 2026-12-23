#if Command
    import Git
    package import Rule

    extension Rule.Sweep.Expectations {
        package struct Reading: Sendable {
            let losses: [(commit: Git.Commit, loss: Loss)]
            let gained: Swift.Set<Check.Key>
        }
    }

    extension Rule.Sweep.Expectations.Reading {
        package func findings() -> [Rule.Sweep.Expectations.Finding] {
            losses.map { .init($0.loss, of: $0.commit) }
        }

        package static func findings(of readings: [Self]) -> [[Rule.Sweep.Expectations.Finding]] {
            let gained = readings.reduce(into: Swift.Set()) { $0.formUnion($1.gained) }
            return readings.map { reading in
                reading.losses.compactMap { commit, loss in
                    !loss.keys.isEmpty && loss.keys.allSatisfy(gained.contains) ? nil : .init(loss, of: commit)
                }
            }
        }
    }
#endif
