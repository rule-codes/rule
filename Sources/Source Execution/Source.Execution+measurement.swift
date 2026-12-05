extension Source.Execution {
    /// The complete transitional source-measurement engine set.
    ///
    /// - Parameter generated: the paths, as a subject lists them, of its
    ///   files that say they are generated; swift-linter does not read them.
    public init(
        process: Source.Engine.Process,
        generated: @escaping @Sendable (Source.Subject) -> Swift.Set<Swift.String> = { _ in [] }
    ) throws(Error) {
        try self.init(
            drivers: [
                .swiftFormat(process: process),
                .swiftLint(process: process),
                .linter(process: process, generated: generated),
            ]
        )
    }
}
