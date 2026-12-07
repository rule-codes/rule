public import Rule_Model

extension Rule.Composition.Result {
    /// What became of a member in a run of the composition.
    public enum State: Swift.String, Swift.Sendable, Swift.CaseIterable {
        /// It builds, and its tests pass or it has none.
        case green
        /// Its sources or its tests do not compile, or a test fails.
        case red
        /// Its tests are left out on purpose: `--without-tests`, or a clash of target names leaves it out.
        case excepted
        /// A member it depends on does not compile, so it is left out.
        case notbuilt
        /// The run ended before its tests ran: the build failed without an error in a member's files, or it did
        /// not succeed in the rounds it had.
        case notrun
    }
}

extension Rule.Composition.Result.State {

    /// Whether the state counts as a failure of the run: red, not built or not run.
    public var failed: Swift.Bool {
        switch self {
        case .green, .excepted: false
        case .red, .notbuilt, .notrun: true
        }
    }
}
