#if Command
    internal import Git
    import Product_Macro
    package import Rule

    extension Rule.Required {
        @Memberwise
        package struct Report: Hashable, Sendable {
            package let obligations: [Obligation]
            package let strays: [Stray]
            package let tests: [Test]
        }
    }

    extension Rule.Required.Report {
        package init(_ input: Rule.Required.Input, laws: Rule.Required.Laws) {
            let tests = Rule.Required.tests(in: input, laws: laws)
            let library = Rule.Required.Package(input, laws: laws)
            var meeting: Swift.Set<Rule.Required.Test> = []
            let obligations = library.owed().map { owed in
                let able = tests.filter { $0.expects && library.meets(owed.need, $0, laws: laws) }
                let homes = library.homes(of: owed)
                let own = able.filter(homes)
                meeting.formUnion(own)
                let state: Rule.Required.Obligation.State =
                    if let test = own.first {
                        .met(test)
                    } else if let test = able.first {
                        .elsewhere(test)
                    } else {
                        .unmet
                    }
                return Rule.Required.Obligation(
                    declaration: owed.declaration,
                    kind: owed.kind,
                    detail: owed.detail,
                    file: owed.file,
                    line: owed.line,
                    place: library.places[owed.file.description] ?? "",
                    state: state
                )
            }
            self.init(obligations: obligations, strays: library.strays(tests, meeting: meeting), tests: tests)
        }

        package var declarations: (owed: Swift.Int, met: Swift.Int, elsewhere: Swift.Int, unmet: Swift.Int) {
            var worst: [Swift.String: Swift.Int] = [:]
            for obligation in obligations {
                let rank =
                    switch obligation.state {
                    case .met: 0
                    case .elsewhere: 1
                    case .unmet: 2
                    }
                let key = "\(obligation.file):\(obligation.line):\(obligation.declaration)"
                worst[key] = Swift.max(worst[key] ?? 0, rank)
            }
            return (worst.count, worst.values.count { $0 == 0 }, worst.values.count { $0 == 1 }, worst.values.count { $0 == 2 })
        }
    }
#endif
