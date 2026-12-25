#if Command
    internal import Rule

    extension Rule.Laws {
        struct Reference: Hashable {
            let path: [Swift.String]
            let scope: [Swift.String]
        }
    }
#endif
