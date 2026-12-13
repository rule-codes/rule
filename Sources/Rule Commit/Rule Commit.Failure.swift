extension `Rule Commit` {
    enum Failure: Swift.Error {
        case tool(any Swift.Error)
    }
}

extension `Rule Commit`.Failure: Swift.CustomStringConvertible {
    var description: Swift.String {
        switch self {
        case .tool(let error): "\(error)"
        }
    }
}
