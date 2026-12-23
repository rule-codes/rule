#if Command
    extension Rule.Source.Artifact.Schema {
        package struct Coder: JSON.Coding {
            package init() {}
        }
    }

    extension Rule.Source.Artifact.Schema.Coder {
        package var shape: JSON.Shape { .string }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Artifact.Schema {
            Rule::Rule.Source.Artifact.Schema(try JSON.String().parse(&input))
        }

        package func serialize(_ output: borrowing Rule::Rule.Source.Artifact.Schema, into buffer: inout [Swift.UInt8]) throws(JSON.Error) {
            try JSON.String().serialize(output.token, into: &buffer)
        }
    }
#endif
