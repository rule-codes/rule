public import File_System
public import JSON
public import Rule
public import Source_Profile

extension Rule.Source {
    public struct Preparation: Sendable {
        public let policyRevision: Swift.String
        public let binding: Binding
        public let swiftFormatExecutable: Swift.String
        public let swiftFormatTool: Rule::Rule.Source.Profile.Digest
        public let swiftFormatXcodeBuild: Swift.String?
        public let swiftLintExecutable: Swift.String
        public let swiftLint: Tool
        public let linterExecutable: Swift.String
        public let linter: Tool
        public let directory: File.Directory
        public let profiles: [Swift.String: Rule::Rule.Source.Profile.Digest]
        public let verifiedProfiles: [Swift.String]

        public init(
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
    public var swiftLintTool: Rule::Rule.Source.Profile.Digest { swiftLint.digest }
    public var linterTool: Rule::Rule.Source.Profile.Digest { linter.digest }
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
    public static let schema = 7
}

extension Rule.Source.Preparation: JSON.Coded {
    public static var coder: Coder { Coder() }
}

extension Rule.Source.Preparation.Tool.Origin: JSON.Coded {
    public static var coder: Coder { Coder() }
}

extension Rule.Source.Preparation.Tool.Coder {
    public var shape: JSON.Shape { object.shape }

    public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule.Source.Preparation.Tool {
        let (origin, digest) = try object.parse(&input)
        return Rule.Source.Preparation.Tool(origin: origin, digest: digest)
    }

    public func serialize(
        _ output: borrowing Rule.Source.Preparation.Tool,
        into buffer: inout [Swift.UInt8]
    ) throws(JSON.Error) {
        try object.serialize((output.origin, output.digest), into: &buffer)
    }
}
