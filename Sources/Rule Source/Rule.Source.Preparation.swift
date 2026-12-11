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

    public struct Tool: Sendable {
        public let origin: Origin
        public let digest: Rule::Rule.Source.Profile.Digest

        public init(
            origin: Origin,
            digest: Rule::Rule.Source.Profile.Digest
        ) {
            self.origin = origin
            self.digest = digest
        }
    }
}

extension Rule.Source.Preparation.Tool {
    public enum Origin: Sendable, Equatable {
        case published(asset: Swift.String)
        case local
    }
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
    public struct Coder: JSON.Coding {
        public let object = JSON.Object(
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

        public init() {}

        public var shape: JSON.Shape { object.shape }

        public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule.Source.Preparation {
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

        public func serialize(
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

    public static var coder: Coder { Coder() }
}

extension Rule.Source.Preparation.Tool: JSON.Coded {
    public struct Coder: JSON.Coding {
        public let object = JSON.Object(
            JSON.Member("origin", Rule.Source.Preparation.Tool.Origin.coder),
            JSON.Member("digest", Rule::Rule.Source.Profile.Digest.coder)
        )

        public init() {}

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

    public static var coder: Coder { Coder() }
}

extension Rule.Source.Preparation.Tool.Origin: JSON.Coded {
    public struct Coder: JSON.Coding {
        public let object = JSON.Object(
            JSON.Member("kind", JSON.String()),
            JSON.Member("asset", JSON.Optional(JSON.String(), nulls: .omitted), absent: .some(nil))
        )

        public init() {}

        public var shape: JSON.Shape { object.shape }

        public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule.Source.Preparation.Tool.Origin {
            let (kind, asset) = try object.parse(&input)
            switch (kind, asset) {
            case ("published", let asset?): return .published(asset: asset)
            case ("local", nil): return .local
            default: throw .typeMismatch(expected: "published or local source tool origin", got: kind)
            }
        }

        public func serialize(
            _ output: borrowing Rule.Source.Preparation.Tool.Origin,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            switch copy output {
            case .published(let asset): try object.serialize(("published", asset), into: &buffer)
            case .local: try object.serialize(("local", nil), into: &buffer)
            }
        }
    }

    public static var coder: Coder { Coder() }
}
