#if Command
    import ASCII
    package import Rule

    extension Rule.CI.Canon.Gitignore {
        package struct Render: Sendable, Equatable {
            package let canon: String

            package init(canon: Rule.CI.Canon.Gitignore) throws(Error) {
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
        package func callAsFunction(
            over existing: Rule.CI.Canon.Gitignore?
        ) -> String {
            _ = existing
            return canon
        }
    }

    extension Rule.CI.Canon.Gitignore.Render.Error {
        package var message: String {
            switch self {
            case .terminatorAbsent:
                "canon has no \(Rule.CI.Canon.Gitignore.terminator) marker"

            case .capabilityBlockAbsent:
                "canon has no closed capability admission block"
            }
        }
    }
#endif
