#if Command
    package import Rule
    internal import Rule_Sweep

    extension Rule.Fork.Oracle {
        package struct Together: Swift.Equatable {
            package let tests: Listing
            package private(set) var rounds: Swift.Int = 0
            private var failed: [Swift.String: Swift.Int] = [:]

            package init(_ tests: Listing) {
                self.tests = tests
            }
        }
    }

    extension Rule.Fork.Oracle.Together {
        package static var most: Swift.Int { 10 }

        package static var width: Swift.Int { 16 }

        package func failures(of test: Swift.String) -> Swift.Int { failed[test] ?? 0 }

        package func isOver(for sought: Rule.Fork.Oracle.Listing) -> Swift.Bool {
            rounds >= Self.most || sought.tests.allSatisfy { failures(of: $0) > 0 }
        }

        package mutating func take(reports: [Swift.String], spread: Swift.Set<Swift.String> = []) {
            rounds += 1
            let found = Rule.Sweep.XUnit.failures(in: reports).filter { !Rule.Fork.Oracle.isNamed($0, in: spread) }
            for test in tests.failed(found).tests { failed[test, default: 0] += 1 }
        }
    }
#endif
