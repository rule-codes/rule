#if Command
    package import JSON
    import Path

    extension Rule.Source.Profile.Engine {
        package struct Coder: JSON.Coding {
            package let object = JSON.Object(
                JSON.Member("id", Rule::Rule.Source.Engine.ID.coder),
                JSON.Member("executable", JSON.String()),
                JSON.Member("tool", Rule::Rule.Source.Profile.Digest.coder),
                JSON.Member("configuration", Rule::Rule.Source.Profile.Digest.coder),
                JSON.Member("configurationPath", JSON.String()),
                JSON.Member("environment", JSON.Dictionary(JSON.String())),
                JSON.Member("artifactKinds", JSON.Array(Rule::Rule.Source.Artifact.Kind.coder)),
                JSON.Member("rules", JSON.Array(Rule::Rule.Source.Check.ID.coder))
            )

            package init() {}
        }
    }

    extension Rule.Source.Profile.Engine.Coder {
        package var shape: JSON.Shape { object.shape }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Profile.Engine {
            let output = try object.parse(&input)
            let path: Path::Path
            do throws(Path::Path.Error) { path = try Path::Path(validating: output.4) } catch {
                throw .typeMismatch(expected: "a configuration path", got: "\"\(output.4)\" (\(error))")
            }
            return Rule::Rule.Source.Profile.Engine(
                id: output.0,
                executable: output.1,
                tool: output.2,
                environment: output.5,
                artifactKinds: output.6,
                rules: output.7,
                configuration: .init(digest: output.3, path: path)
            )
        }

        package func serialize(
            _ output: borrowing Rule::Rule.Source.Profile.Engine,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            let engine = copy output
            try object.serialize(
                (
                    engine.id,
                    engine.executable,
                    engine.tool,
                    engine.configuration.digest,
                    engine.configuration.path.description,
                    engine.environment,
                    engine.artifactKinds,
                    engine.rules
                ),
                into: &buffer
            )
        }
    }
#endif
