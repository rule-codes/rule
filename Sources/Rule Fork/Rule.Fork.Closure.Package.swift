#if Command
    internal import Path
    internal import File_System
    import Product_Macro
    internal import Rule
    internal import Package

    extension Rule.Fork.Closure {
        @Memberwise
        package struct Package: Swift.Sendable, Swift.Hashable {
            package var manifest: Swift.String
            package var files: [Swift.String: Swift.String]
            package var licence: Swift.String? = nil
        }
    }

    extension Rule.Fork.Closure.Package {
        static let roots = ["Sources", "Source", "src", "srcs"]

        var modules: Swift.Set<Swift.String> {
            Swift.Set(targets([".target(", ".systemLibrary(", ".binaryTarget("]).map { Package::Package.Module(of: $0.name).name })
        }

        var library: [Swift.String: Swift.String] {
            let others = targets([".testTarget(", ".macro(", ".executableTarget(", ".plugin("]).flatMap(\.directories)
            let own = Self.roots + targets([".target("]).compactMap(\.path)
            func directory(_ text: Swift.String) -> File.Directory? { Path::Path(checking: text).map { File.Directory($0) } }
            return files.filter { file in
                guard let path = Path::Path(checking: file.key) else { return false }
                return own.contains { Self.holds(directory($0), path) } && !others.contains { Self.holds(directory($0), path) }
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

        static func holds(_ directory: File.Directory?, _ path: Path::Path) -> Swift.Bool {
            guard let stated = directory?.path.string else { return true }
            let directory = stated.hasPrefix("./") ? Swift.String(stated.dropFirst(2)) : stated
            return directory.isEmpty || directory == "." || path.string.hasPrefix(directory.hasSuffix("/") ? directory : directory + "/")
        }
    }
#endif
