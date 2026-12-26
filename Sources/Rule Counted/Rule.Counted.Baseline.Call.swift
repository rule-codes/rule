#if Command
    import Rule

    extension Rule.Counted.Baseline {
        package struct Call: Hashable {
            package let target: Swift.String
            package let call: Swift.String

            package init(target: Swift.String, call: Swift.String) {
                self.target = target
                self.call = call
            }
        }
    }
#endif
