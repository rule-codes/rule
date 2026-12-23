#if Command
    extension Rule.Source.Artifact.Digest {
        package struct Coder: JSON.Coding {
            package init() {}
        }
    }

    extension Rule.Source.Artifact.Digest.Coder {
        package var shape: JSON.Shape { .string }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Artifact.Digest {
            Rule::Rule.Source.Artifact.Digest(try JSON.String().parse(&input))
        }

        package func serialize(_ output: borrowing Rule::Rule.Source.Artifact.Digest, into buffer: inout [Swift.UInt8]) throws(JSON.Error) {
            try JSON.String().serialize(output.hex, into: &buffer)
        }
    }
#endif
