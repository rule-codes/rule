#if Command
    import Cardinal
    package import Rule
    import Rule_Composition
    package import Sweep

    extension Rule.Sweep {
        package enum Proof: Swift.Sendable, Swift.Hashable {
            case tests(ran: Swift.Int, passed: Swift.Int)
            case builds(because: Swift.String)
        }
    }

    extension Rule.Sweep.Proof {
        package static let undeclared = Self.builds(because: "its manifest declares no test target")

        package static let elsewhere = Self.builds(because: "each of its test files compiles on another platform only")

        package init?(log: Swift.String) {
            guard let counted = Rule.Composition.Log.tests(in: log), counted > 0 else { return nil }
            let events = Rule.Composition.Log.plain(log).split(separator: "\n").compactMap { Rule.Sweep.Reason.test(Swift.String($0)) }
            let skipped = events.count { $0.event == .skipped }
            let unmeasured = Rule.Composition.Log.unmeasured(in: log)
            let failed = Swift.Set(events.filter { $0.event == .failed }.map(\.name)).subtracting(unmeasured).count
            self.init(counted: counted, skipped: skipped, failed: failed, unmeasured: unmeasured.count)
        }

        package init?(modules: [Rule.Sweep.XUnit.Module]) {
            self.init(
                counted: modules.reduce(0) { $0 + $1.tests },
                skipped: modules.reduce(0) { $0 + $1.skipped },
                failed: modules.reduce(0) { $0 + $1.failed }
            )
        }

        init?(counted: Swift.Int, skipped: Swift.Int, failed: Swift.Int, unmeasured: Swift.Int = 0) {
            guard counted > 0 else { return nil }
            let ran = Swift.max(0, counted - skipped - unmeasured)
            self =
                ran > 0
                ? .tests(ran: ran, passed: Swift.max(0, ran - failed))
                : .builds(because: unmeasured > 0 ? "none of its \(counted) tests ran and could be measured" : "each of its \(counted) tests is skipped on this platform")
        }

        package static func + (first: Self, second: Self) -> Self {
            switch (first, second) {
            case (.tests(let ran, let passed), .tests(let more, let good)): .tests(ran: ran + more, passed: passed + good)
            case (.tests, .builds): first
            case (.builds, _): second
            }
        }
    }

    extension Sweep::Sweep.Result {
        package func proved(by proof: Rule.Sweep.Proof?) -> Self {
            var result = self
            switch proof {
            case .tests(let ran, let passed):
                result.tests = Cardinal(UInt(clamping: ran))
                result.passed = Cardinal(UInt(clamping: passed))

            case .builds(let reason):
                result.untested = reason

            case nil: break
            }
            guard !result.proves else { return result }
            result.state = .notrun
            result.detail = "it builds, but no test is known to have run, and nothing says why: \(detail)"
            return result
        }
    }
#endif
