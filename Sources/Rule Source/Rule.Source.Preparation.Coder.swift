internal import File_System
package import JSON
package import Rule
package import Source_Profile

extension Rule.Source.Preparation {
    package struct Coder: JSON.Coding {
        package let object = JSON.Object(
            JSON.Member("schema", JSON.Number<Swift.Int>()),
            JSON.Member("policyRevision", JSON.String()),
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
            swiftFormatExecutable: output.3,
            swiftFormatTool: output.4,
            swiftLintExecutable: output.6,
            swiftLint: output.7,
            linterExecutable: output.8,
            linter: output.9,
            directory: directory,
            profiles: output.11,
            verifiedProfiles: output.12,
            swiftFormatXcodeBuild: output.5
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
                preparation.swiftFormatExecutable,
                preparation.swiftFormatTool,
                preparation.swiftFormatXcodeBuild,
                preparation.swiftLintExecutable,
                preparation.swiftLint,
                preparation.linterExecutable,
                preparation.linter,
                preparation.directory.path.string,
                preparation.profiles,
                preparation.verifiedProfiles
            ),
            into: &buffer
        )
    }
}
