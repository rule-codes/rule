#if Command
    package import JSON

    extension Rule.Source.Measurement {
        package struct Coder: JSON.Coding {
            package let object = JSON.Object(
                JSON.Member("engine", Rule.Source.Engine.ID.coder),
                JSON.Member("subject", Rule.Source.Subject.coder),
                JSON.Member("activeRules", JSON.Array(Rule.Source.Check.ID.coder)),
                JSON.Member("applicableRules", JSON.Array(Rule.Source.Check.ID.coder)),
                JSON.Member("files", JSON.Array(JSON.String())),
                JSON.Member("observations", JSON.Array(Rule.Source.Check.Observation.coder)),
                JSON.Member("suppressions", JSON.Array(Rule.Source.Finding.coder)),
                JSON.Member("repairs", JSON.Array(Rule.Source.Repair.Evidence.coder)),
                JSON.Member("controls", JSON.Array(Rule.Source.Check.Control.Evidence.coder)),
                JSON.Member("verdict", Rule.Source.Measurement.Verdict.coder)
            )

            package init() {}
        }
    }

    extension Rule.Source.Measurement.Coder {
        package var shape: JSON.Shape { object.shape }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule.Source.Measurement {
            let output = try object.parse(&input)
            return Rule.Source.Measurement(
                engine: output.0,
                subject: output.1,
                rules: .init(active: output.2, applicable: output.3),
                files: output.4,
                observations: output.5,
                suppressions: output.6,
                repairs: output.7,
                controls: output.8,
                verdict: output.9
            )
        }

        package func serialize(
            _ output: borrowing Rule.Source.Measurement,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            let measurement = copy output
            try object.serialize(
                (
                    measurement.engine,
                    measurement.subject,
                    measurement.rules.active,
                    measurement.rules.applicable,
                    measurement.files,
                    measurement.observations,
                    measurement.suppressions,
                    measurement.repairs,
                    measurement.controls,
                    measurement.verdict
                ),
                into: &buffer
            )
        }
    }
#endif
