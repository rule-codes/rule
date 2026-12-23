#if Command
    import Product_Macro
    package import Rule

    extension Rule.Limits {
        @Memberwise
        package struct Finding: Hashable, Sendable {
            package let code: Code
            package let subject: Swift.String
            package let place: Place?
            package let advice: Swift.String
        }
    }

    extension Rule.Limits.Finding {
        package init(_ test: Rule.Limits.Test, _ verdict: Rule.Limits.Verdict) {
            let limit = Rule.Limits.spelled(Rule.Limits.test)
            let advice =
                switch verdict {
                case .slow(let processor):
                    "uses \(Rule.Limits.spelled(processor)) of processor time, over the limit of \(limit): test a smaller case"

                case .waits(let wall, let processor):
                    "takes \(Rule.Limits.spelled(wall)) and computes for \(Rule.Limits.spelled(processor)) of it, so it waits: "
                        + "let the test advance a Clock.Test instead of waiting"
                }
            self.init(code: .test, subject: test.name, place: test.place, advice: advice)
        }

        package static func package(_ name: Swift.String, processor: Swift.Duration) -> Self? {
            guard processor > Rule.Limits.package else { return nil }
            return .init(
                code: .package,
                subject: name,
                place: nil,
                advice: "its tests use \(Rule.Limits.spelled(processor)) of processor time, over the limit of "
                    + "\(Rule.Limits.spelled(Rule.Limits.package)): make the slowest tests smaller"
            )
        }

        package static func runaway(_ target: Swift.String, running: Rule.Limits.Test?, after seconds: Swift.Int) -> Self {
            .init(
                code: .runaway,
                subject: running?.name ?? target,
                place: running?.place,
                advice: "was stopped after \(seconds) s of processor time: find what never ends"
            )
        }
    }

    extension Rule.Limits.Finding: CustomStringConvertible {
        package var description: Swift.String { "\(code)\t\(subject)\t\(place.map { "\($0)" } ?? "-")\t\(advice)" }
    }
#endif
