#if Command
    package import Git
    package import Package_Manager_Model
    internal import Path
    package import Rule

    extension Rule.Fork.Follow {
        package struct Folders: Swift.Sendable, Swift.Equatable {
            package var tests: Swift.Set<Git.Path>
            package var sources: Swift.Set<Git.Path>
            package var root: Swift.Bool

            package init(tests: Swift.Set<Git.Path>, sources: Swift.Set<Git.Path>, root: Swift.Bool = false) {
                self.tests = tests
                self.sources = sources
                self.root = root
            }
        }
    }

    extension Rule.Fork.Follow.Folders {
        package init(_ manifest: Package.Manifest.Evaluation, holding paths: [Git.Path]) {
            let held = Self.held(by: paths)
            self.init(tests: [], sources: [])
            for target in manifest.targets {
                let folders = Self.folders(of: target, among: held)
                if target.kind == .test { tests.formUnion(folders) } else { sources.formUnion(folders) }
                if folders.isEmpty, target.kind != .test, target.path != nil { root = true }
            }
        }

        package func union(_ other: Rule.Fork.Follow.Folders) -> Rule.Fork.Follow.Folders {
            Self(tests: tests.union(other.tests), sources: sources.union(other.sources), root: root || other.root)
        }

        func isTest(_ path: Git.Path) -> Swift.Bool {
            tests.contains { path.isWithin($0) }
        }

        func isSource(_ path: Git.Path) -> Swift.Bool {
            source(of: path) != nil || (root && path.components.first?.first != ".")
        }

        func source(of path: Git.Path) -> Git.Path? {
            sources.filter { path.isWithin($0) }.max { $0.components.count < $1.components.count }
        }

        static func held(by paths: some Swift.Sequence<Git.Path>) -> Swift.Set<Git.Path> {
            var held: Swift.Set<Git.Path> = []
            for path in paths {
                var folder = path
                while let parent = Git.Path(rawValue: folder.components.dropLast().joined(separator: "/")), held.insert(parent).inserted {
                    folder = parent
                }
            }
            return held
        }

        static func folders(of target: Package.Manifest.Target, among held: Swift.Set<Git.Path>) -> [Git.Path] {
            guard let stated = target.path?.string else {
                let candidates = ["Tests", "Sources", "Source", "src", "srcs", "Plugins"].compactMap { Git.Path(rawValue: "\($0)/\(target.name)") }
                return candidates.filter(held.contains)
            }
            guard let folder = Self.plain(stated) else { return (target.sources ?? []).compactMap(Self.plain) }
            return [folder]
        }

        static func plain(_ stated: Swift.String) -> Git.Path? {
            Git.Path(rawValue: stated.split(separator: "/").filter { $0 != "." }.joined(separator: "/"))
        }
    }
#endif
