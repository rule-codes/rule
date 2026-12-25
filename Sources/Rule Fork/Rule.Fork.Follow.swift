#if Command
    package import Git
    package import Rule

    extension Rule.Fork {
        package struct Follow: Swift.Sendable, Swift.Equatable {
            package var tree: [Git.Path: File] = [:]
            package var tests: [Git.Path] = []
            package var lost: [Git.Path] = []
            package var changed: [Git.Path] = []
            package var new: [Git.Path] = []
            package var orphans: [Git.Path] = []
            package var kept: [Git.Path] = []
            package var left: [Git.Path] = []
            package var deletions: [Deletion] = []

            package init(
                fork: [Git.Path: File],
                from base: [Git.Path: File],
                to tag: [Git.Path: File],
                folders: Folders
            ) {
                for path in Swift.Set(fork.keys).union(base.keys).union(tag.keys).sorted() {
                    let own = fork[path]
                    if Self.isManifest(path) || (base[path] == nil && tag[path] == nil) {
                        tree[path] = own
                    } else if folders.isTest(path) || (Self.isBesideTests(path) && own != nil) {
                        test(path, own: own, base: base[path], tag: tag[path])
                    } else {
                        source(path, own: own, base: base[path], tag: tag[path], folders: folders)
                    }
                }
                let held = Folders.held(by: fork.keys)
                orphans = new.filter { path in folders.source(of: path).map { !held.contains($0) } ?? false }
            }
        }
    }

    extension Rule.Fork.Follow {
        package static func isManifest(_ path: Git.Path) -> Swift.Bool {
            let name = "\(path)"
            guard path.components.count == 1 else { return false }
            return name == "Package.swift" || (name.hasPrefix("Package@swift-") && name.hasSuffix(".swift"))
        }

        static func isBesideTests(_ path: Git.Path) -> Swift.Bool { path.isWithin("Tests") }

        private mutating func test(_ path: Git.Path, own: File?, base: File?, tag: File?) {
            tree[path] = tag
            if own != tag, own != base { lost.append(path) }
            if tag == nil {
                deletions.append(Deletion(path: path, standing: own == nil ? .absent : .removed))
            } else if own != tag {
                tests.append(path)
            }
        }

        private mutating func source(_ path: Git.Path, own: File?, base: File?, tag: File?, folders: Folders) {
            if tag == nil {
                let standing: Deletion.Standing = own == nil ? .absent : own == base ? .removed : .kept
                tree[path] = standing == .kept ? own : nil
                deletions.append(Deletion(path: path, standing: standing))
            } else if own == tag {
                tree[path] = own
            } else if own != base {
                tree[path] = own
                if tag != base { kept.append(path) }
            } else if base != nil {
                tree[path] = tag
                changed.append(path)
            } else if folders.isSource(path) || Self.isBesideTests(path) {
                tree[path] = tag
                new.append(path)
            } else {
                left.append(path)
            }
        }

        package func sides(of tag: [Git.Path: File]) -> (upstream: Swift.Int, fork: Swift.Int) {
            let upstream = tree.count { tag[$0.key] == $0.value }
            return (upstream, tree.count - upstream)
        }
    }
#endif
