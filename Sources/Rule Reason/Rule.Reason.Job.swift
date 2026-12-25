#if Command
    internal import Rule

    extension Rule.Reason {
        package struct Job: Hashable {
            package let number: Swift.Int

            package init?(_ number: Swift.Int) {
                guard number > 0 else { return nil }
                self.number = number
            }
        }
    }
#endif
