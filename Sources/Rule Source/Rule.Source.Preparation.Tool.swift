internal import File_System
package import JSON
package import Rule
package import Source_Profile

extension Rule.Source.Preparation {
    package struct Tool: Sendable {
        package let origin: Origin
        package let digest: Rule::Rule.Source.Profile.Digest

        package init(
            origin: Origin,
            digest: Rule::Rule.Source.Profile.Digest
        ) {
            self.origin = origin
            self.digest = digest
        }
    }
}

extension Rule.Source.Preparation.Tool {
}

extension Rule.Source.Preparation.Tool: JSON.Coded {
    package static var coder: Coder { Coder() }
}
