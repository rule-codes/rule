#if Command
    extension Rule.Source.Engine {
        package struct Process: Sendable {
            package let run:
                @Sendable (
                    _ executable: Swift.String,
                    _ arguments: [Swift.String],
                    _ directory: Swift.String,
                    _ environment: [Swift.String: Swift.String]
                ) async -> Result

            package init(
                run:
                    @escaping @Sendable (
                        _ executable: Swift.String,
                        _ arguments: [Swift.String],
                        _ directory: Swift.String,
                        _ environment: [Swift.String: Swift.String]
                    ) async -> Result
            ) {
                self.run = run
            }
        }
    }
#endif
