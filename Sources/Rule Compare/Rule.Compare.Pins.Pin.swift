package import Git
import Rule

extension Rule.Compare.Pins {
    package struct Pin: Sendable, Equatable {
        package let checkout: Swift.String
        package let revision: Git.Object.ID

        package init(checkout: Swift.String, revision: Git.Object.ID) {
            self.checkout = checkout
            self.revision = revision
        }
    }
}
