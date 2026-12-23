#if Command
    extension Resources {
        struct Fault: Swift.Error {
            let underlying: any Swift.Error

            init(_ underlying: some Swift.Error) {
                self.underlying = underlying
            }
        }
    }
#endif
