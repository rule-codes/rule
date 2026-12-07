public import Rule_Model

extension Rule.GitHub.Release {
    public enum Error: Swift.Error, Sendable, CustomStringConvertible {
        /// The `gh` transport itself failed.
        case transport(Rule.GitHub.Transport.Error)
        /// The API answered with a status the operation does not admit.
        case status(path: Swift.String, status: Swift.Int)
        /// The API answered with a shape the operation cannot read.
        case malformed(Swift.String)
    }
}

extension Rule.GitHub.Release.Error {

    public var description: Swift.String {
        switch self {
        case .transport(let error): error.description
        case .status(let path, let status): "GET \(path) answered \(status)"
        case .malformed(let message): message
        }
    }
}
