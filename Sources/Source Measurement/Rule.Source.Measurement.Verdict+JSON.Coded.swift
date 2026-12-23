#if Command
    extension Rule.Source.Measurement.Verdict: JSON.Coded {
        package struct Coder: JSON.Coding {
            package let object = JSON.Object(
                JSON.Member("state", JSON.String()),
                JSON.Member(
                    "findings",
                    JSON.Optional(JSON.Array(Rule::Rule.Source.Finding.coder), nulls: .omitted),
                    absent: .some(nil)
                ),
                JSON.Member(
                    "reasons",
                    JSON.Optional(JSON.Array(Rule::Rule.Source.Reason.coder), nulls: .omitted),
                    absent: .some(nil)
                )
            )

            package init() {}
        }

        package static var coder: Coder { Coder() }
    }

    extension Rule.Source.Measurement.Verdict.Coder {
        package var shape: JSON.Shape { object.shape }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Measurement.Verdict {
            let (state, findings, reasons) = try object.parse(&input)
            switch (state, findings, reasons) {
            case ("clean", nil, nil): return .clean
            case ("findings", let findings?, nil) where !findings.isEmpty: return .findings(findings)
            case ("unmeasured", nil, let reasons?) where !reasons.isEmpty: return .unmeasured(reasons)
            case ("not-requested", nil, nil): return .notRequested
            default: throw .typeMismatch(expected: "measurement verdict", got: state)
            }
        }

        package func serialize(
            _ output: borrowing Rule::Rule.Source.Measurement.Verdict,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            switch copy output {
            case .clean: try object.serialize(("clean", nil, nil), into: &buffer)
            case .findings(let findings): try object.serialize(("findings", findings, nil), into: &buffer)
            case .unmeasured(let reasons): try object.serialize(("unmeasured", nil, reasons), into: &buffer)
            case .notRequested: try object.serialize(("not-requested", nil, nil), into: &buffer)
            }
        }
    }
#endif
