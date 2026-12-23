#if Command
    package import Rule

    extension Rule.Composition {
        package struct Case: Swift.Sendable, Swift.Equatable {
            package var name: Swift.String
            package var conditions: [Swift.String]
            package var tests: [Test]

            package init(name: Swift.String, conditions: [Swift.String] = [], tests: [Test]) {
                self.name = name
                self.conditions = conditions
                self.tests = tests
            }
        }
    }
#endif
