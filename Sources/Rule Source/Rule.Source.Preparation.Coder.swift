#if Command
    internal import File_System
    package import JSON
    internal import JSON_Version
    package import Rule
    package import Source_Profile
    package import Version

    extension Rule.Source.Preparation {
        package struct Coder: JSON.Coding {
            package let object = JSON.Object(
                JSON.Member("schema", JSON.Number<Swift.Int>()),
                JSON.Member("policyRevision", Version.Opaque.coder),
                JSON.Member("binding", Rule.Source.Preparation.Binding.coder),
                JSON.Member("swiftFormatExecutable", JSON.String()),
                JSON.Member("swiftFormatTool", Rule::Rule.Source.Profile.Digest.coder),
                JSON.Member("swiftFormatXcodeBuild", JSON.Optional(JSON.String())),
                JSON.Member("swiftLintExecutable", JSON.String()),
                JSON.Member("swiftLint", Rule.Source.Preparation.Tool.coder),
                JSON.Member("linterExecutable", JSON.String()),
                JSON.Member("linter", Rule.Source.Preparation.Tool.coder),
                JSON.Member("directory", JSON.String()),
                JSON.Member("profiles", JSON.Dictionary(Rule::Rule.Source.Profile.Digest.coder)),
                JSON.Member("verifiedProfiles", JSON.Array(JSON.String()))
            )

            package init() {}
        }
    }

    extension Rule.Source.Preparation.Coder {
        package var shape: JSON.Shape { object.shape }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule.Source.Preparation {
            let output = try object.parse(&input)
            guard output.0 == Rule.Source.Preparation.schema else {
                throw .typeMismatch(
                    expected: "source preparation schema \(Rule.Source.Preparation.schema)",
                    got: "other schema"
                )
            }
            let directory: File.Directory
            do throws(File.Path.Error) {
                directory = try File.Directory(validating: output.10)
            } catch {
                throw .typeMismatch(expected: "source preparation directory", got: "invalid path")
            }
            return Rule.Source.Preparation(
                policyRevision: output.1,
                binding: output.2,
                format: .init(executable: output.3, tool: output.4, xcode: output.5),
                lint: .init(executable: output.6, tool: output.7),
                linter: .init(executable: output.8, tool: output.9),
                directory: directory,
                profiles: output.11,
                verifiedProfiles: output.12
            )
        }

        package func serialize(
            _ output: borrowing Rule.Source.Preparation,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            let preparation = copy output
            try object.serialize(
                (
                    Rule.Source.Preparation.schema,
                    preparation.policyRevision,
                    preparation.binding,
                    preparation.format.executable,
                    preparation.format.tool,
                    preparation.format.xcode,
                    preparation.lint.executable,
                    preparation.lint.tool,
                    preparation.linter.executable,
                    preparation.linter.tool,
                    preparation.directory.path.string,
                    preparation.profiles,
                    preparation.verifiedProfiles
                ),
                into: &buffer
            )
        }
    }
#endif
