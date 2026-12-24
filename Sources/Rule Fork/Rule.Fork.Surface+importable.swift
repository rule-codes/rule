#if Command
    internal import Rule

    extension Rule.Fork.Surface {
        package static func importable(manifest: Swift.String) -> Swift.String {
            guard manifest.contains(".executableTarget("), !manifest.contains("plugins:") else { return manifest }
            return manifest + """

                do {
                    let tools = ["executable", "plugin", "test"]
                    package.products.removeAll { !($0 is Product.Library) }
                    let named = Set(
                        package.targets.filter { !tools.contains($0.type.rawValue) }.flatMap(\\.dependencies).compactMap { dependency -> String? in
                            switch dependency {
                            case .targetItem(let name, _), .byNameItem(let name, _): return name
                            default: return nil
                            }
                        }
                    )
                    package.targets.removeAll { tools.contains($0.type.rawValue) && !named.contains($0.name) }
                }

                """
        }
    }
#endif
