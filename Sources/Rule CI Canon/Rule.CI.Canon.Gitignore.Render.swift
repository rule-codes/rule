import ASCII
public import Rule

extension Rule.CI.Canon.Gitignore {
    public struct Render: Sendable, Equatable {
        public let canon: String

        public init(canon: Rule.CI.Canon.Gitignore) throws(Error) {
            guard canon.isGenerated else { throw .terminatorAbsent }
            let normalized = canon.text.normalized(to: .lf)
            guard
                normalized.contains(
                    Rule.CI.Canon.Gitignore.Capability.block
                )
            else { throw .capabilityBlockAbsent }
            self.canon = canon.text
        }
    }
}

extension Rule.CI.Canon.Gitignore.Render {
    public func callAsFunction(
        over existing: Rule.CI.Canon.Gitignore?
    ) -> String {
        _ = existing
        return canon
    }

    public enum Error: Swift.Error, Sendable, Equatable {
        case terminatorAbsent
        case capabilityBlockAbsent
    }
}

extension Rule.CI.Canon.Gitignore.Render.Error {

    public var message: String {
        switch self {
        case .terminatorAbsent:
            "canon has no \(Rule.CI.Canon.Gitignore.terminator) marker"

        case .capabilityBlockAbsent:
            "canon has no closed six-capability admission block"
        }
    }
}
