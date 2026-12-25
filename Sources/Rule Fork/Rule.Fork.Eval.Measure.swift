#if Command
    package import JSON
    import Product_Macro
    package import Rule

    extension Rule.Fork.Eval {
        @Memberwise
        package struct Measure: Swift.Sendable, Swift.Hashable {
            package var suite: Swift.String
            package var metric: Rule.Fork.Eval.Metric
            package var before: Swift.Int
            package var after: Swift.Int
        }
    }

    extension Rule.Fork.Eval.Measure {
        package var factor: Swift.Int {
            guard before != after else { return 1_000 }
            let (product, overflow) = after.multipliedReportingOverflow(by: 1_000)
            return overflow ? after / Swift.max(before, 1) * 1_000 : product / Swift.max(before, 1)
        }

        package var said: Swift.String {
            "\(suite): \(after) \(metric.unit), \(before) in the original (\(Self.times(factor)))"
        }

        package static func times(_ factor: Swift.Int) -> Swift.String {
            let hundredths = Swift.String(factor % 1_000 / 10)
            return "×\(factor / 1_000).\(hundredths.count < 2 ? "0" : "")\(hundredths)"
        }

        package var json: JSON {
            .object([("suite", .string(suite)), ("metric", .string(metric.rawValue)), ("before", .number(before)), ("after", .number(after))])
        }

        package static func slower(_ measures: [Rule.Fork.Eval.Measure], known: Rule.Fork.Eval.Reached) -> [Swift.String] {
            measures.filter { $0.metric == .wall && ($0.factor > 1_200 || known.holds($0.suite)) }
                .sorted { ($1.factor, $0.suite) < ($0.factor, $1.suite) }.map(\.suite)
        }

        package static func all(
            before: [Swift.String: Rule.Fork.Eval.Amounts],
            after: [Swift.String: Rule.Fork.Eval.Amounts]
        ) -> [Rule.Fork.Eval.Measure] {
            before.keys.sorted().flatMap { suite -> [Rule.Fork.Eval.Measure] in
                guard let first = before[suite], let last = after[suite] else { return [] }
                return Rule.Fork.Eval.Metric.allCases.compactMap { metric in
                    guard let before = first.measured(metric), let after = last.measured(metric) else { return nil }
                    return .init(suite: suite, metric: metric, before: before, after: after)
                }
            }
        }
    }
#endif
