#if Command
    package import Version
    package import JSON
    package import Rule
    import Rule_Composition

    extension Rule.Fork.Oracle {
        package struct Original: Swift.Sendable, Swift.Equatable {
            package var failing: Swift.Set<Swift.String>

            package init(failing: Swift.Set<Swift.String>) {
                self.failing = failing
            }

            package init?(comparison: JSON, on platform: Swift.String) {
                let build = Self.build(in: comparison, on: platform)
                guard let build, let unpassed = build["before"]["unpassed"].array, ["green", "red"].contains(Swift.String(build["before"]["state"])),
                    !["compile", "crash"].contains(Swift.String(build["before"]["reason"])),
                    Swift.String(build["before"]["untested"] as JSON?) == nil
                else { return nil }
                let failed = unpassed.filter { Swift.String($0["outcome"]) == "failed" }
                self.init(failing: Swift.Set(failed.map { Swift.String($0["test"]).replacing("/", with: ".") }))
            }
        }
    }

    extension Rule.Fork.Oracle.Original {
        package static func compiles(in comparison: JSON, on platform: Swift.String) -> Swift.Bool {
            guard let build = Self.build(in: comparison, on: platform) else { return false }
            let state = Swift.String(build["before"]["state"])
            return state == "green" || (state == "red" && Swift.String(build["before"]["reason"]) != "compile")
        }

        package static func uncompiled(in output: Swift.String, under clone: Swift.String) -> Swift.String? {
            for line in Rule.Composition.Log.plain(output).split(separator: "\n") {
                guard let place = Rule.Fork.Oracle.Round.place(inError: line), place.path.hasPrefix("\(clone)/") else { continue }
                let inside = place.path.dropFirst(clone.count + 1)
                guard !inside.hasPrefix(".build/") else { continue }
                return "\(inside):\(place.line):\(place.column): error: \(place.message)"
            }
            return nil
        }

        package static func other(in comparison: JSON, than version: Version::Version.Opaque) -> Swift.String? {
            Swift.String(comparison["version"] as JSON?).flatMap { $0 == version.value ? nil : $0 }
        }

        private static func build(in comparison: JSON, on platform: Swift.String) -> JSON? {
            (comparison["builds"].array ?? []).first { Swift.String($0["platform"]) == platform }
        }

        package static func location(of repository: Rule.Repository.Slug) -> Swift.String {
            "https://rule.codes/packages/\(repository.description.lowercased())/comparison.json"
        }
    }
#endif
