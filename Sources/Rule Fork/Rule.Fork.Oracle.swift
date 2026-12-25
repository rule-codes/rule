#if Command
    package import Rule
    import Rule_Composition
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

        package static func gaps(failures: [Rule.Sweep.XUnit.Failure], failing theirs: Swift.Set<Swift.String>) -> (fork: [Gap], upstream: [Gap]) {
            let all = Self.gaps(failures: failures)
            return (all.filter { !theirs.contains($0.symbol) }, all.filter { theirs.contains($0.symbol) })
        }

        package static func isNamed(_ failure: Rule.Sweep.XUnit.Failure, in tests: Swift.Set<Swift.String>) -> Swift.Bool {
            let test = "\(failure.suite).\(failure.name)"
            return tests.contains { test == $0 || test.hasSuffix(".\($0)") }
        }

        package static func errors(of failure: Rule.Sweep.XUnit.Failure, in texts: [Swift.String]) -> [Swift.String] {
            var errors: [Swift.String] = []
            for text in texts {
                for line in Rule.Composition.Log.plain(text).split(separator: "\n") {
                    guard let stated = Rule.Composition.Log.stated(by: line) else { continue }
                    let test = stated.test.hasPrefix("-[") ? Swift.String(stated.test.dropFirst(2).dropLast()).replacing(" ", with: ".") : stated.test
                    let error = Swift.String(line)
                    if Self.isNamed(failure, in: [test]), !errors.contains(error) { errors.append(error) }
                }
            }
            return errors.isEmpty ? [failure.message] : errors
        }

        package static func explained(_ failure: Rule.Sweep.XUnit.Failure, in texts: [Swift.String]) -> Rule.Sweep.XUnit.Failure {
            guard failure.message == "failure", let error = Self.errors(of: failure, in: texts).first,
                let stated = Rule.Composition.Log.stated(by: Swift.Substring(error))
            else { return failure }
            var failure = failure
            failure.message = Swift.String(stated.message)
            return failure
        }
    }
#endif
