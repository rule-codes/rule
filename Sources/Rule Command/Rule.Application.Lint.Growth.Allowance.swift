#if Command
    package import Rule

    extension Rule.Application.Lint.Growth {
        package struct Allowance: Sendable, Equatable {
            package let lines: Swift.Int
            package let reason: Swift.String
        }
    }

    extension Rule.Application.Lint.Growth.Allowance {
        package static let push = Self(
            lines: 50,
            reason: "over the real commits of two products, a step of 50 lines per target stopped most of the lines that "
                + "belonged in a lower package (rule-codes/Issues#264)"
        )
    }
#endif
