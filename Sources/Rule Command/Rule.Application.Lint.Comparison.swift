#if Command
    package import File_System
    package import Git
    package import Git_Client
    package import Rule

    extension Rule.Application.Lint {
        package struct Comparison: Sendable, Equatable {
            package let base: Git.Object.ID
            package let files: [Swift.String]
            package let deleted: [Swift.String]
        }
    }

    extension Rule.Application.Lint.Comparison {
        package var removed: Swift.Bool { !deleted.isEmpty }
    }

    extension Rule.Application.Lint.Comparison {
        package init(at given: File.Path, git: Git.Client) throws(Rule::Rule.Error) {
            let root: File.Path
            do throws(File.System.Canonical.Error) {
                root = try File.System.Canonical.resolve(given)
            } catch {
                throw .filesystem("cannot resolve \(given): \(error)")
            }
            let head: Git.Object.ID
            let upstream: Git.Object.ID
            do throws(Git.Client.Error) {
                head = try git.head(at: root)
                upstream = try git.head("refs/remotes/origin/main", at: root)
            } catch {
                throw .unmeasured(
                    "the Git checkout at \(root) has no origin/main to compare with, so what a push brings is not known; "
                        + "fetch it"
                )
            }
            let found: Git.Object.ID?
            let shallow: Swift.Bool
            do throws(Git.Client.Error) {
                found = try git.base(of: head, and: upstream, at: root)
                shallow = try git.shallow(at: root)
            } catch {
                throw .unmeasured("cannot find where the Git checkout at \(root) left origin/main: \(error)")
            }
            guard let base = found else {
                let cause =
                    shallow
                    ? "the clone is shallow and does not reach that point; run `git fetch --unshallow origin`"
                    : "they share no history"
                throw .unmeasured("cannot find where the Git checkout at \(root) left origin/main: \(cause)")
            }
            let tracked: [Swift.String]
            let untracked: [Swift.String]
            let paths: [Swift.String]
            let top: Swift.String
            do throws(Git.Client.Error) {
                tracked = try git.changes(since: base, at: root)
                untracked = try git.status(at: root)
                    .filter { $0.index == .untracked }
                    .map { Swift.String(decoding: $0.path, as: Swift.UTF8.self) }
                paths = try git.paths(at: root)
                top = try git.top(at: root)
            } catch {
                throw .unmeasured("cannot compare the Git checkout at \(root) with origin/main: \(error)")
            }
            let package = Rule.Application.Lint.folder(of: "\(root)", in: top)
            func present(_ relative: Swift.String) -> Swift.Bool {
                do throws(File.Path.Error) {
                    return File(root / (try File.Path(relative))).stat.isFile
                } catch {
                    return false
                }
            }
            self.base = base
            self.files = Rule.Application.Lint.changed(tracked + untracked, among: paths, package: package)
                .filter(present)
            self.deleted = tracked.compactMap { entry in
                guard entry.hasPrefix(package), entry.hasSuffix(".swift") else { return nil }
                let local = Swift.String(entry.dropFirst(package.count))
                return present(local) ? nil : local
            }
        }
    }

    extension Rule.Application.Lint.Comparison {
        package func empty(subject: Swift.String, messages: Swift.Int = 0) -> Swift.String {
            let commit = "\(base)".prefix(12)
            let selection =
                removed
                ? "no Swift file that differs from origin/main at \(commit) is left to lint"
                : "no Swift file differs from origin/main at \(commit)"
            let outcome = messages == 0 ? "(exit 0)" : "\(messages) errors in commit messages (exit 1)"
            return "rule codes lint: \(subject), changed files: \(selection); nothing was linted \(outcome)"
        }

        static func pending(
            _ after: [Git.Status.Entry],
            before: [Git.Status.Entry],
            package: Swift.String
        ) -> [Swift.String] {
            let dirty = Swift.Set(before.map(\.path))
            return
                after
                .filter { $0.index != .untracked && !dirty.contains($0.path) }
                .map { entry in
                    let path = Swift.String(decoding: entry.path, as: Swift.UTF8.self)
                    let file = path.hasPrefix(package) ? Swift.String(path.dropFirst(package.count)) : path
                    return "rule codes lint: \(file) was committed and the repair changed it: "
                        + "a new change that still has to be committed"
                }
        }
    }
#endif
