#if Command
    package import Git
    internal import JSON_Macros

    extension Rule.Source {
        @Coded
        package struct Subject: Hashable, Sendable {
            package let identity: Swift.String
            package let root: Swift.String
            package let artifacts: [Artifact]

            package init(identity: Swift.String, root: Swift.String, artifacts: [Artifact]) {
                self.identity = identity
                self.root = root
                self.artifacts = artifacts.sorted { $0.path < $1.path }
            }
        }
    }

    extension Rule.Source.Subject {

        package var governed: Self {
            .init(
                identity: identity,
                root: root,
                artifacts: artifacts.filter {
                    if case .control = $0.purpose { return false }
                    return true
                }
            )
        }

        package func paths(of kind: Rule.Source.Artifact.Kind) -> [Git.Path] {
            artifacts.filter { $0.kind == kind }.map { $0.path }
        }
    }
#endif
