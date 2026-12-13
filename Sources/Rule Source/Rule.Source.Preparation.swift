package import File_System
package import JSON
package import Rule
package import Source_Profile

extension Rule.Source {
    package struct Preparation: Sendable {
        package let policyRevision: Swift.String
        package let binding: Binding
        package let swiftFormatExecutable: Swift.String
        package let swiftFormatTool: Rule::Rule.Source.Profile.Digest
        package let swiftFormatXcodeBuild: Swift.String?
        package let swiftLintExecutable: Swift.String
        package let swiftLint: Tool
        package let linterExecutable: Swift.String
        package let linter: Tool
        package let directory: File.Directory
        package let profiles: [Swift.String: Rule::Rule.Source.Profile.Digest]
        package let verifiedProfiles: [Swift.String]

        package init(
            policyRevision: Swift.String,
            binding: Binding,
            swiftFormatExecutable: Swift.String,
            swiftFormatTool: Rule::Rule.Source.Profile.Digest,
            swiftLintExecutable: Swift.String,
            swiftLint: Tool,
            linterExecutable: Swift.String,
            linter: Tool,
            directory: File.Directory,
            profiles: [Swift.String: Rule::Rule.Source.Profile.Digest],
            verifiedProfiles: [Swift.String],
            swiftFormatXcodeBuild: Swift.String? = nil
        ) {
            self.policyRevision = policyRevision
            self.binding = binding
            self.swiftFormatExecutable = swiftFormatExecutable
            self.swiftFormatTool = swiftFormatTool
            self.swiftFormatXcodeBuild = swiftFormatXcodeBuild
            self.swiftLintExecutable = swiftLintExecutable
            self.swiftLint = swiftLint
            self.linterExecutable = linterExecutable
            self.linter = linter
            self.directory = directory
            self.profiles = profiles
            self.verifiedProfiles = verifiedProfiles
        }
    }
}

extension Rule.Source.Preparation {
    package var swiftLintTool: Rule::Rule.Source.Profile.Digest { swiftLint.digest }
    package var linterTool: Rule::Rule.Source.Profile.Digest { linter.digest }
}

extension Rule.Source.Preparation {
    func location(of name: Swift.String) -> Swift.String {
        do throws(File.Path.Component.Error) {
            let component = try File.Path.Component(name)
            return directory[file: component].description
        } catch {
            return "\(directory)/\(name)"
        }
    }
}

extension Rule.Source.Preparation {
    package static let schema = 7
}

extension Rule.Source.Preparation: JSON.Coded {
    package static var coder: Coder { Coder() }
}

extension Rule.Source.Preparation.Tool.Origin: JSON.Coded {
    package static var coder: Coder { Coder() }
}

extension Rule.Source.Preparation.Tool.Coder {
    package var shape: JSON.Shape { object.shape }

    package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule.Source.Preparation.Tool {
        let (origin, digest) = try object.parse(&input)
        return Rule.Source.Preparation.Tool(origin: origin, digest: digest)
    }

    package func serialize(
        _ output: borrowing Rule.Source.Preparation.Tool,
        into buffer: inout [Swift.UInt8]
    ) throws(JSON.Error) {
        try object.serialize((output.origin, output.digest), into: &buffer)
    }
}
