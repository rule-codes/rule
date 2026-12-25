#if Command
    import File_System
    import Git
    public import Rule

    extension Rule.Repository.Policy {
        public enum Symlink {}
    }

    extension Rule.Repository.Policy.Symlink {
        public static func findings(at root: Swift.String) throws(Error) -> [Finding] {
            let top: File.Directory
            do { top = try File.Directory(validating: root) } catch { throw .unreadableRoot(root) }
            guard let initial = Rule.Repository.Policy.names(at: top) else {
                throw .unreadableRoot(root)
            }

            var findings: [Finding] = []
            var pending = initial
            while let path = pending.popLast() {
                let absolute = root + "/" + path
                let filePath: File.Path
                do { filePath = try File.Path(absolute) } catch { throw .unreadablePath(path) }
                let stat = File(filePath).stat
                guard stat.isSymlink else {
                    if stat.isDirectory {
                        guard let children = Rule.Repository.Policy.names(at: File.Directory(filePath)) else {
                            throw .unreadablePath(path)
                        }
                        pending.append(contentsOf: children.map { path + "/" + $0 })
                    }
                    continue
                }
                if !stat.exists {
                    do throws(Git.Path.Error) {
                        findings.append(.init(path: try Git.Path(path)))
                    } catch {
                        throw .unreadablePath(path)
                    }
                }
            }
            return findings.sorted { $0.path < $1.path }
        }
    }
#endif
