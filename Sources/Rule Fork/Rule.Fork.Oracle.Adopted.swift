#if Command
    package import JSON
    internal import Rule
    import Rule_Composition

    extension Rule.Fork.Oracle {
        package struct Adopted {
            package let text: Swift.String

            package init(dump: JSON, named names: [Swift.String], beside declared: [Swift.String], on platform: Swift.String) {
                let known = Swift.Set(names).union(declared)
                let targets = (dump["targets"].array ?? []).filter { Swift.String($0["type"]) == "test" && names.contains(Swift.String($0["name"])) }
                let lines = targets.map { "    \(Self.target($0, known: known, on: platform)),\n" }
                text = lines.isEmpty ? "" : "\npackage.targets += [\n\(lines.joined())]\n"
            }
        }
    }

    extension Rule.Fork.Oracle.Adopted {
        package static let undotted: Swift.String = """

            #if os(Linux)
            for target in package.targets where target.type == .test && target.name.contains(".") {
                target.path = target.path ?? "Tests/\\(target.name)"
                target.name = target.name.split(separator: ".", omittingEmptySubsequences: false).joined(separator: "_")
            }
            #endif

            """

        private static func target(_ target: JSON, known: Swift.Set<Swift.String>, on platform: Swift.String) -> Swift.String {
            let dependencies = (target["dependencies"].array ?? []).compactMap { dependency -> Swift.String? in
                guard let parts = dependency["target"].array ?? dependency["byName"].array, let name = parts.first.map({ Swift.String($0) }),
                    known.contains(name), parts.dropFirst().allSatisfy({ Self.holds($0, on: platform) })
                else { return nil }
                return ".target(name: \(Rule.Composition.literal(name)))"
            }
            var arguments = ["name: \(Rule.Composition.literal(Swift.String(target["name"])))", "dependencies: [\(dependencies.joined(separator: ", "))]"]
            if let path = Swift.String(target["path"] as JSON?) { arguments.append("path: \(Rule.Composition.literal(path))") }
            for key in ["exclude", "sources"] {
                guard let values = target[key].array else { continue }
                arguments.append("\(key): [\(values.map { Rule.Composition.literal(Swift.String($0)) }.joined(separator: ", "))]")
            }
            let resources = (target["resources"].array ?? []).compactMap { resource in
                resource["rule"].object?.first.map { ".\($0.key)(\(Rule.Composition.literal(Swift.String(resource["path"]))))" }
            }
            if !resources.isEmpty { arguments.append("resources: [\(resources.joined(separator: ", "))]") }
            for tool in ["c", "cxx", "swift", "linker"] {
                let settings = (target["settings"].array ?? []).filter { Swift.String($0["tool"]) == tool }.compactMap { Self.setting($0, on: platform) }
                if !settings.isEmpty { arguments.append("\(tool)Settings: [\(settings.joined(separator: ", "))]") }
            }
            return ".testTarget(\(arguments.joined(separator: ", ")))"
        }

        private static func setting(_ setting: JSON, on platform: Swift.String) -> Swift.String? {
            guard Self.holds(setting["condition"], on: platform), let kind = setting["kind"].object?.first,
                ["define", "headerSearchPath", "linkedFramework", "linkedLibrary"].contains(kind.key)
            else { return nil }
            let parts = Swift.String(kind.value["_0"]).split(separator: "=", maxSplits: kind.key == "define" ? 1 : 0, omittingEmptySubsequences: false)
            return ".\(kind.key)(\(parts.map { Rule.Composition.literal(Swift.String($0)) }.joined(separator: ", to: ")))"
        }

        private static func holds(_ condition: JSON, on platform: Swift.String) -> Swift.Bool {
            let platforms = (condition["platformNames"].array ?? []).map { Swift.String($0) }
            return (platforms.isEmpty || platforms.contains(platform)) && Swift.String(condition["config"]) != "release"
        }
    }
#endif
