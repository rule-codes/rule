#if Command
    internal import Rule

    extension Rule.Fork.Closure.Surface {
        struct File {
            var imports: [Swift.String: Access] = [:]
            var signatures: Swift.Set<Swift.String> = []
        }
    }
#endif
