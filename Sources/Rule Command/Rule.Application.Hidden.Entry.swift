#if Command
    import Rule

    extension Rule.Application.Hidden {
        struct Entry {
            let function: Swift.String
            let sources: [Swift.String]
            let lines: [Swift.String]
        }
    }
#endif
