internal import File_System
public import JSON
public import Rule
public import Source_Profile

extension Rule.Source.Preparation {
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
}

extension Rule.Source.Preparation.Tool: JSON.Coded {
    public static var coder: Coder { Coder() }
}
