#if Command
    extension Rule.Source.Profile.Digest {
        package struct Coder: JSON.Coding {
            package init() {}
        }
    }

    extension Rule.Source.Profile.Digest.Coder {
        package var shape: JSON.Shape { .string }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Profile.Digest {
            Rule::Rule.Source.Profile.Digest(try JSON.String().parse(&input))
        }

        package func serialize(_ output: borrowing Rule::Rule.Source.Profile.Digest, into buffer: inout [Swift.UInt8]) throws(JSON.Error) {
            try JSON.String().serialize(output.hex, into: &buffer)
        }
    }
#endif
