public import Lint_Place

extension Guidance.Rule<Lint.Place> {
    public static var all: [Self] {
        sql + architecture
    }
}
