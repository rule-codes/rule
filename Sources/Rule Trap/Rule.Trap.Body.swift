#if Command
    internal import Path
    package import Rule

    extension Rule.Trap {
        struct Body {
            let usr: Swift.String
            let name: Swift.String
            let file: Path::Path
            let package: Swift.String
            let module: Swift.String
            let own: Swift.Bool
            let expanded: Swift.Bool
            let visible: Swift.Bool
            let start: Swift.Int
            let end: Swift.Int
            var found: [Found] = []
            var calls: [Found] = []
            var parameters: [Swift.String] = []
            var summary = Summary()
            var symbols: [Swift.String] = []
            var source: Source?
        }
    }
#endif
