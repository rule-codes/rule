#if Command
    import Product_Macro
    internal import Rule

    extension Rule.Fork.Closure {
        @Memberwise
        package struct Package: Swift.Sendable, Swift.Hashable {
            package var manifest: Swift.String
            package var files: [Swift.String: Swift.String]
        }
    }

    extension Rule.Fork.Closure.Package {
        static let roots = ["Sources", "Source", "src", "srcs"]

        var modules: Swift.Set<Swift.String> {
            Swift.Set(targets([".target(", ".systemLibrary(", ".binaryTarget("]).map { Self.module($0.name) })
        }

        var library: [Swift.String: Swift.String] {
            let others = targets([".testTarget(", ".macro(", ".executableTarget(", ".plugin("]).flatMap(\.directories)
            let own = Self.roots + targets([".target("]).compactMap(\.path)
            return files.filter { file in
                own.contains { Self.holds($0, file.key) } && !others.contains { Self.holds($0, file.key) }
            }
        }

        private func targets(_ kinds: [Swift.String]) -> [(name: Swift.String, path: Swift.String?, directories: [Swift.String])] {
            Rule.Fork.Closure.calls(in: manifest).compactMap { call in
                guard kinds.contains(call.name),
                    let name = Rule.Fork.Closure.literal(after: "name:", in: call.arguments).first
                else { return nil }
                let path = Rule.Fork.Closure.literal(after: "path:", in: call.arguments).first
                let directories = path.map { [$0] } ?? (Self.roots + ["Tests", "Plugins"]).map { "\($0)/\(name)" }
                return (name, path, directories)
            }
        }

        static func module(_ target: Swift.String) -> Swift.String {
            Swift.String(target.map { Rule.Fork.Closure.word($0) ? $0 : "_" })
        }

        static func holds(_ directory: Swift.String, _ path: Swift.String) -> Swift.Bool {
            let directory = directory.hasPrefix("./") ? Swift.String(directory.dropFirst(2)) : directory
            return directory.isEmpty || directory == "." || path.hasPrefix(directory.hasSuffix("/") ? directory : directory + "/")
        }
    }
#endif
