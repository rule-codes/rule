#if Command
    extension Rule.Source.Artifact.Provenance.Owner {
        package struct Coder: JSON.Coding {
            package init() {}
        }
    }

    extension Rule.Source.Artifact.Provenance.Owner.Coder {
        package var shape: JSON.Shape { .string }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Artifact.Provenance.Owner {
            Rule::Rule.Source.Artifact.Provenance.Owner(try JSON.String().parse(&input))
        }

        package func serialize(_ output: borrowing Rule::Rule.Source.Artifact.Provenance.Owner, into buffer: inout [Swift.UInt8]) throws(JSON.Error) {
            try JSON.String().serialize(output.identity, into: &buffer)
        }
    }
#endif
