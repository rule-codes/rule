internal import Rule

extension Rule.Composition.Result {
    package enum State: Swift.String, Swift.Sendable, Swift.CaseIterable {
        case green
        case red
        case excepted
        case notbuilt
        case notrun
    }
}

extension Rule.Composition.Result.State {

    package var failed: Swift.Bool {
        switch self {
        case .green, .excepted: false
        case .red, .notbuilt, .notrun: true
        }
    }
}
