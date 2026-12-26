#if Command
    internal import Path
    internal import Rule

    extension Rule.Trap {
        struct File: Hashable {
            let package: Swift.String
            let path: Path::Path
        }
    }
#endif
