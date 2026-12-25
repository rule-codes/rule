#if Command
    import Git
    package import JSON
    import Product_Macro
    package import Rule

    extension Rule.Fork {
        @Memberwise
        package struct Eval: Swift.Sendable, Swift.Hashable {
            package var subject: Rule.Fork.Oracle.Subject
            package var baseline: Swift.String
            package var platform: Swift.String
            package var load: Rule.Fork.Eval.Load
            package var seconds: Swift.Int
            package var measures: [Rule.Fork.Eval.Measure]
            package var unmeasured: [Rule.Fork.Eval.Unmeasured]
        }
    }

    extension Rule.Fork.Eval {
        package var gaps: [Rule.Fork.Eval.Measure] {
            measures.filter { $0.metric.judged && $0.factor > Self.noise }
                .sorted { ($1.factor, $0.suite, $0.metric.rawValue) < ($0.factor, $1.suite, $1.metric.rawValue) }
        }

        package var json: JSON {
            .object([
                ("repository", .string(subject.repository.description)),
                ("sha", .string(subject.revision.description)),
                ("upstream", .string(subject.upstream)),
                ("matches", .string(subject.matches)),
                ("baseline", .string(baseline)),
                ("platform", .string(platform)),
                ("load", .string(load.rawValue)),
                ("seconds", .number(seconds)),
                ("measures", .array(measures.map(\.json))),
                ("unmeasured", .array(unmeasured.map(\.json))),
            ])
        }

        package static let noise = 1_050
    }
#endif
