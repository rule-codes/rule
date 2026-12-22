package import Rule

extension Rule.Required {
    package struct Fact: Hashable, Sendable {
        package let name: Swift.String
        package let line: Swift.Int
        package let body: Body
        package let isSettable: Swift.Bool
        package let isFailable: Swift.Bool

        package init(
            name: Swift.String,
            line: Swift.Int,
            body: Body,
            isSettable: Swift.Bool = false,
            isFailable: Swift.Bool = false
        ) {
            self.name = name
            self.line = line
            self.body = body
            self.isSettable = isSettable
            self.isFailable = isFailable
        }
    }
}
