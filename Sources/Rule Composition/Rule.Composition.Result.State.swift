public import Rule

extension Rule.Composition.Result {
    public enum State: Swift.String, Swift.Sendable, Swift.CaseIterable {
        case green
        case red
        case excepted
        case notbuilt
        case notrun
    }
}

extension Rule.Composition.Result.State {

    public var failed: Swift.Bool {
        switch self {
        case .green, .excepted: false
        case .red, .notbuilt, .notrun: true
        }
    }
}
