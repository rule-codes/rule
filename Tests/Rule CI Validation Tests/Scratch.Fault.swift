#if Command
    extension Scratch {
        struct Fault: Swift.Error {
            let underlying: any Swift.Error

            init(_ underlying: some Swift.Error) {
                self.underlying = underlying
            }
        }
    }
#endif
