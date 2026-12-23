#if Command
    extension Rule.Source.Report {
        package struct Coder: JSON.Coding {
            package let object = JSON.Object(
                JSON.Member("schema", JSON.Number<Swift.Int>()),
                JSON.Member("scope", Rule::Rule.Source.Report.Scope.coder),
                JSON.Member("profile", Rule::Rule.Source.Profile.Digest.coder),
                JSON.Member("commitment", Rule::Rule.Source.Report.Commitment.coder),
                JSON.Member("subjects", JSON.Array(Rule::Rule.Source.Subject.coder)),
                JSON.Member("references", JSON.Array(Rule::Rule.Source.Reason.coder)),
                JSON.Member("measurements", JSON.Array(Rule::Rule.Source.Measurement.coder)),
                JSON.Member("artifactEvidence", JSON.Array(Rule::Rule.Source.Artifact.Evidence.coder)),
                JSON.Member("controlEvidence", JSON.Array(Rule::Rule.Source.Check.Control.Evidence.coder))
            )

            package init() {}
        }
    }

    extension Rule.Source.Report.Coder {
        package var shape: JSON.Shape { object.shape }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Report {
            let output = try object.parse(&input)
            guard output.0 == Rule::Rule.Source.Report.schema else {
                throw .typeMismatch(expected: "source report schema 10", got: "other schema")
            }
            return Rule::Rule.Source.Report(
                scope: output.1,
                profile: output.2,
                commitment: output.3,
                subjects: output.4,
                references: output.5,
                measurements: output.6,
                artifacts: output.7,
                controls: output.8
            )
        }

        package func serialize(
            _ output: borrowing Rule::Rule.Source.Report,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            let report = copy output
            try object.serialize(
                (
                    Rule::Rule.Source.Report.schema,
                    report.scope,
                    report.profile,
                    report.commitment,
                    report.subjects,
                    report.references,
                    report.measurements,
                    report.artifacts,
                    report.controls
                ),
                into: &buffer
            )
        }
    }
#endif
