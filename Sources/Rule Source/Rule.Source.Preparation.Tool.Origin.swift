internal import File_System
internal import JSON
public import Rule
internal import Source_Profile

extension Rule.Source.Preparation.Tool {
    public enum Origin: Sendable, Equatable {
        case published(asset: Swift.String)
        case local
    }
}
