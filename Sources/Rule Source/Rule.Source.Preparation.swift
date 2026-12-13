package import File_System
package import JSON
package import Rule
package import Source_Profile

extension Rule.Source {
    package struct Preparation: Sendable {
        package let policyRevision: Swift.String
        package let binding: Binding
        package let format: Format
        package let lint: Installation
        package let linter: Installation
        package let directory: File.Directory
        package let profiles: [Swift.String: Rule::Rule.Source.Profile.Digest]
        package let verifiedProfiles: [Swift.String]

        package init(
            policyRevision: Swift.String,
            binding: Binding,
            format: Format,
            lint: Installation,
            linter: Installation,
            directory: File.Directory,
            profiles: [Swift.String: Rule::Rule.Source.Profile.Digest],
            verifiedProfiles: [Swift.String]
        ) {
            self.policyRevision = policyRevision
            self.binding = binding
            self.format = format
            self.lint = lint
            self.linter = linter
            self.directory = directory
            self.profiles = profiles
            self.verifiedProfiles = verifiedProfiles
        }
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
