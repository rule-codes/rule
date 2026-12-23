#if Command
    extension Rule.Source.Artifact.Provenance {
        package struct Coder: JSON.Coding {
            package let object = JSON.Object(
                JSON.Member("status", JSON.String()),
                JSON.Member(
                    "binding",
                    JSON.Optional(Rule::Rule.Source.Artifact.Provenance.Generated.coder, nulls: .omitted),
                    absent: .some(nil)
                )
            )

            package init() {}
        }
    }

    extension Rule.Source.Artifact.Provenance.Coder {
        package var shape: JSON.Shape { object.shape }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Artifact.Provenance {
            let (status, binding) = try object.parse(&input)
            switch (status, binding) {
            case ("authored", nil): return .authored
            case ("generated", let binding?): return .generated(binding)
            default: throw .typeMismatch(expected: "authored or generated provenance", got: status)
            }
        }

        package func serialize(
            _ output: borrowing Rule::Rule.Source.Artifact.Provenance,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            switch copy output {
            case .authored: try object.serialize(("authored", nil), into: &buffer)
            case .generated(let binding): try object.serialize(("generated", binding), into: &buffer)
            }
        }
    }
#endif
