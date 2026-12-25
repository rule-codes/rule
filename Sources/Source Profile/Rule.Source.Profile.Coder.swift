#if Command
    internal import JSON_Version
    package import Version

    extension Rule.Source.Profile {
        package struct Coder: JSON.Coding {
            package let object = JSON.Object(
                JSON.Member("schema", JSON.Number<Swift.Int>()),
                JSON.Member("revision", Version.Opaque.coder),
                JSON.Member("engines", JSON.Array(Rule::Rule.Source.Profile.Engine.coder))
            )

            package init() {}
        }
    }

    extension Rule.Source.Profile.Coder {
        package var shape: JSON.Shape { object.shape }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Profile {
            let (schema, revision, engines) = try object.parse(&input)
            guard schema == Rule::Rule.Source.Profile.schema else {
                throw .typeMismatch(expected: "source profile schema 2", got: "other schema")
            }
            return Rule::Rule.Source.Profile(revision: revision, engines: engines)
        }

        package func serialize(
            _ output: borrowing Rule::Rule.Source.Profile,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            try object.serialize((Rule::Rule.Source.Profile.schema, output.revision, output.engines), into: &buffer)
        }
    }
#endif
