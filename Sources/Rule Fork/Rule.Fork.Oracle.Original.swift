#if Command
    package import JSON
    internal import Rule

    extension Rule.Fork.Oracle {
        package struct Original: Swift.Sendable, Swift.Equatable {
            package var failing: Swift.Set<Swift.String>

            package init(failing: Swift.Set<Swift.String>) {
                self.failing = failing
            }

            package init?(comparison: JSON, on platform: Swift.String) {
                let build = (comparison["builds"].array ?? []).first { Swift.String($0["platform"]) == platform }
                guard let build, let unpassed = build["before"]["unpassed"].array, ["green", "red"].contains(Swift.String(build["before"]["state"])) else { return nil }
                let failed = unpassed.filter { Swift.String($0["outcome"]) == "failed" }
                self.init(failing: Swift.Set(failed.map { Swift.String($0["test"]).replacing("/", with: ".") }))
            }
        }
    }

    extension Rule.Fork.Oracle.Original {
        package static func location(of repository: Swift.String) -> Swift.String {
            "https://rule.codes/packages/\(repository.lowercased())/comparison.json"
        }
    }
#endif
