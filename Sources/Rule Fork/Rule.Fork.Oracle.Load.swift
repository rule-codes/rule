#if Command
    package import Rule
    package import Rule_Sweep

    extension Rule.Fork.Oracle {
        package struct Load: Swift.Sendable, Swift.Equatable {
            package private(set) var pending: Listing
            package private(set) var failed: Listing = .init(tests: [])
            package private(set) var failures: [Rule.Sweep.XUnit.Failure] = []
            package private(set) var runs: Swift.Int = 0
            private var results: [Swift.String: Swift.Int] = [:]

            package init(_ tests: Listing) {
                pending = tests
            }
        }
    }

    extension Rule.Fork.Oracle.Load {
        package static let most: Swift.Int = 3

        package var isOver: Swift.Bool { pending.tests.isEmpty || runs >= Self.most }

        package func results(of test: Swift.String) -> Swift.Int { results[test] ?? 0 }

        package mutating func take(
            reports: [Swift.String],
            spread: Swift.Set<Swift.String> = [],
            isLossFailure: Swift.Bool = false
        ) {
            runs += 1
            let lost = Swift.Set(pending.missing(in: reports).tests)
            let found = Rule.Sweep.XUnit.failures(in: reports).filter { !Rule.Fork.Oracle.isNamed($0, in: spread) }
            let again = Swift.Set(pending.failed(found).tests).union(isLossFailure ? lost : [])
            let taken = Rule.Fork.Oracle.Listing(tests: pending.tests.filter(again.contains))
            failures += found.filter { !taken.unfailed([$0]).contains($0) }
            if isLossFailure { failures += taken.missing(in: reports).failures(message: "it gave no result in a run of the whole suite") }
            for test in pending.tests where !lost.contains(test) || again.contains(test) { results[test, default: 0] += 1 }
            failed.tests += taken.tests
            pending.tests.removeAll(where: again.contains)
        }
    }
#endif
