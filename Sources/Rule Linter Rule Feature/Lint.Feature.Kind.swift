internal import Lint
package import Lint_Place

extension Lint.Feature {
    package enum Kind: Sendable, Hashable {
        case userDefaults
        case withAnimation
        case observingUnanimated
        case unlandedModify
        case derivedState
        case changeOfComputed
        case composableArchitecture1
        case deviceCheck
    }
}
