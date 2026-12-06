public import Lint
internal import Linter_Rule_Rules
internal import Primitives_Linter_Rule_Tower
internal import Rule_Linter_Rule_Naming

extension Lint.Rule.Bundle {

    public static let primitives: [Lint.Rule.Configuration] =
        Lint.Rule.Bundle.rule
        + [

            .enable(.`frozen tower type`),
            .enable(.`clone-less box`, severity: .error),

            .enable(.`carrier column bound`, severity: .error),
        ].`skipping deprecated`
}
