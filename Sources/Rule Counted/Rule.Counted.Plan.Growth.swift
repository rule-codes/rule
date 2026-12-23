#if Command
    package import Rule

    extension Rule.Counted.Plan {
        package struct Growth: Sendable, Hashable {
            package let test: Swift.String
            package let declaration: Swift.String
            package let small: Written
            package let large: Written
            package let uses: [Swift.String]

            init(test: Swift.String, declaration: Swift.String, small: Written, large: Written) {
                self.test = test
                self.declaration = declaration
                self.small = small
                self.large = large
                self.uses = small.uses + large.uses.filter { !small.uses.contains($0) }
            }
        }
    }
#endif
