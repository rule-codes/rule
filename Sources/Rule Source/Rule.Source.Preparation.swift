#if Command
    package import File_System
    package import JSON
    import Product_Macro
    package import Rule
    package import Source_Profile
    package import Version

    extension Rule.Source {
        @Memberwise
        package struct Preparation: Sendable {
            package let policyRevision: Version.Opaque
            package let binding: Binding
            package let format: Format
            package let lint: Installation
            package let linter: Installation
            package let directory: File.Directory
            package let profiles: [Swift.String: Rule::Rule.Source.Profile.Digest]
            package let verifiedProfiles: [Swift.String]
        }
    }

    extension Rule.Source.Preparation {
        func location(of name: Swift.String) -> File.Path {
            do throws(File.Path.Component.Error) {
                return directory[file: try File.Path.Component(name)].path
            } catch {
                return directory[file: File.Path.Component(unchecked: name)].path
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
#endif
