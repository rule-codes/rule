extension Resources {
    /// An operation of the fixture that failed, carrying the error that stopped it.
    struct Fault: Swift.Error {
        let underlying: any Swift.Error

        init(_ underlying: some Swift.Error) {
            self.underlying = underlying
        }
    }
}
