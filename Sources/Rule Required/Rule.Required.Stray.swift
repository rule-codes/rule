package import Rule

extension Rule.Required {
    package struct Stray: Hashable, Sendable {
        package let test: Test
        package let source: Swift.String?

        package init(test: Test, source: Swift.String?) {
            self.test = test
            self.source = source
        }
    }
}

extension Rule.Required.Stray {
    package static let broken = "J2"
}
