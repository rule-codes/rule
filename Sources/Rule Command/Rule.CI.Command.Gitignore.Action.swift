public import Rule
import Rule_CI_Canon

extension Rule.CI.Command.Gitignore {
    public enum Action: Sendable, Equatable {
        case render(canon: String, target: String?)
    }
}
