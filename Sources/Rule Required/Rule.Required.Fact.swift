#if Command
    package import Rule

    extension Rule.Required {
        package struct Fact: Hashable, Sendable {
            package let name: Swift.String
            package let line: Swift.Int
            package let body: Body
            package let isSettable: Swift.Bool
            package let isFailable: Swift.Bool
            package let construction: Rule.Required.Construction?
            package let delegation: Rule.Required.Delegation?

            package init(
                name: Swift.String,
                line: Swift.Int,
                body: Body,
                isSettable: Swift.Bool = false,
                isFailable: Swift.Bool = false,
                construction: Rule.Required.Construction? = nil,
                delegation: Rule.Required.Delegation? = nil
            ) {
                self.name = name
                self.line = line
                self.body = body
                self.isSettable = isSettable
                self.isFailable = isFailable
                self.construction = construction
                self.delegation = delegation
            }
        }
    }
#endif
