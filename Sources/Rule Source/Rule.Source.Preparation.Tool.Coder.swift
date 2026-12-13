internal import File_System
public import JSON
public import Rule
public import Source_Profile

extension Rule.Source.Preparation.Tool {
    public struct Coder: JSON.Coding {
        public let object = JSON.Object(
            JSON.Member("origin", Rule.Source.Preparation.Tool.Origin.coder),
            JSON.Member("digest", Rule::Rule.Source.Profile.Digest.coder)
        )

        public init() {}
    }
}
