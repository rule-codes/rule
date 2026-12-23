#if Command
    package import File_System
    package import Git
    package import Git_Client
    package import Rule

    extension Rule.Application.Lint {
        package struct Growth: Sendable, Equatable {
            package var failing: [Swift.String] = []
            package var notes: [Swift.String] = []
            package var unread = false
        }
    }

    extension Rule.Application.Lint.Growth {
        package static func measure(
            at root: File.Path,
            of repository: Rule::Rule.Repository.Slug,
            git: Git.Client,
            state: @Sendable (Issue) async -> Issue.State = { await Issue.state(of: $0) }
        ) async -> Self {
            let judged = judges(repository)
            do throws(Rule::Rule.Error) {
                return try await measure(at: root, judged: judged, git: git, state: state)
            } catch {
                return Self(notes: ["rule codes lint: target growth was not measured: \(error)"], unread: judged)
            }
        }

        private static func measure(
            at given: File.Path,
            judged: Swift.Bool,
            git: Git.Client,
            state: @Sendable (Issue) async -> Issue.State
        ) async throws(Rule::Rule.Error) -> Self {
            let comparison = try Rule.Application.Lint.Comparison(at: given, git: git)
            let root: File.Path
            let paths: [Swift.String]
            let prefix: Swift.String
            let head: Git.Object.ID
            do throws(File.System.Canonical.Error) {
                root = try File.System.Canonical.resolve(given)
            } catch {
                throw .filesystem("cannot resolve \(given): \(error)")
            }
            do throws(Git.Client.Error) {
                paths = try git.paths(at: root)
                prefix = Rule.Application.Lint.folder(of: "\(root)", in: try git.top(at: root))
                head = try git.head(at: root)
            } catch {
                throw .unmeasured("cannot read the Git checkout at \(root): \(error)")
            }
            let changed = comparison.files + comparison.deleted
            var grown: [Swift.String: Swift.Int] = [:]
            var uncommitted: [Swift.String: Swift.Int] = [:]
            var existed: Swift.Set<Swift.String> = []
            for file in changed {
                guard let target = target(of: file) else { continue }
                let now = lines(of: file, in: root)
                let before = lines(of: file, at: comparison.base, prefix: prefix, root: root, git: git)
                if before != nil { existed.insert(target) }
                grown[target, default: 0] += (now ?? 0) - (before ?? 0)
                uncommitted[target, default: 0] +=
                    (now ?? 0) - (lines(of: file, at: head, prefix: prefix, root: root, git: git) ?? 0)
            }
            let over = grown.filter { $0.value > Allowance.push.lines }.keys.sorted()
            var result = Self()
            guard !over.isEmpty else { return result }
            var commits: [(commit: Git.Commit, targets: Swift.Set<Swift.String>)] = []
            do throws(Git.Client.Error) {
                for commit in try git.commits(after: comparison.base, through: head, at: root) {
                    commits.append((commit, growing(in: try git.patch(of: commit.id, at: root), prefix: prefix)))
                }
            } catch {
                throw .unmeasured("cannot read the commits of \(root) since origin/main: \(error)")
            }
            let unchanged = Swift.Set(paths).subtracting(changed)
            existed.formUnion(unchanged.compactMap(target(of:)))
            let members = Swift.Dictionary(grouping: paths) { target(of: $0) }
            for name in over where existed.contains(name) {
                var reasons: [Swift.String] = []
                for (commit, targets) in commits where targets.contains(name) {
                    let short = "\(commit.id)".prefix(12)
                    let issues = Issue.named(in: commit.message)
                    var states: [(issue: Issue, state: Issue.State)] = []
                    for issue in issues { states.append((issue, await state(issue))) }
                    if states.contains(where: { $0.state == .open }) { continue }
                    let unread = states.filter { $0.state == .unread }
                    if !unread.isEmpty {
                        result.notes += unread.map { entry in
                            "rule codes lint: commit \(short) grows \(name): the state of "
                                + "\(entry.issue.repository)#\(entry.issue.number) was not read, so it passes"
                        }
                    } else if let closed = states.first?.issue {
                        reasons.append("commit \(short) names the closed issue \(closed.repository)#\(closed.number)")
                    } else {
                        reasons.append("commit \(short) names no issue")
                    }
                }
                if uncommitted[name, default: 0] > 0 {
                    reasons.append("growth that is not committed yet: its commit must name an issue")
                }
                guard !reasons.isEmpty else { continue }
                let after = (members[name] ?? []).reduce(0) { $0 + (lines(of: $1, in: root) ?? 0) }
                let line =
                    "Sources/\(name): \(judged ? "error" : "note"): [target growth] the target grew from "
                    + "\(after - grown[name, default: 0]) to \(after) lines, more than \(Allowance.push.lines) "
                    + "(\(reasons.joined(separator: "; "))). Look here: put the code in the lowest package that owns the "
                    + "idea, or name in the commit message the open issue that asks for the growth, as owner/name#number"
                if judged { result.failing.append(line) } else { result.notes.append(line) }
            }
            return result
        }

        static func judges(_ repository: Rule::Rule.Repository.Slug) -> Swift.Bool {
            repository.owner == Rule::Rule.products
                || (repository.owner == Rule::Rule.organization && repository.name == "rule")
        }

        static func target(of path: Swift.String) -> Swift.String? {
            let parts = path.split(separator: "/")
            guard parts.count > 2, parts[0] == "Sources", path.hasSuffix(".swift") else { return nil }
            let name = Swift.String(parts[1])
            return name.hasSuffix("Test Support") || name.hasSuffix("Tests") ? nil : name
        }

        static func count(_ bytes: [Swift.UInt8]) -> Swift.Int {
            Swift.String(decoding: bytes, as: Swift.UTF8.self).split(whereSeparator: \.isNewline)
                .count { !$0.allSatisfy(\.isWhitespace) }
        }

        static func lines(of file: Swift.String, in root: File.Path) -> Swift.Int? {
            do {
                let bytes = try File(root / (try File.Path(file))).read.bytes()
                return count(bytes.map(\.bitPattern))
            } catch {
                return nil
            }
        }

        private static func lines(
            of file: Swift.String,
            at commit: Git.Object.ID,
            prefix: Swift.String,
            root: File.Path,
            git: Git.Client
        ) -> Swift.Int? {
            guard let path = Git.Path(rawValue: prefix + file) else { return nil }
            do throws(Git.Client.Error) {
                return try git.contents(of: path, at: commit, in: root).map(count)
            } catch {
                return nil
            }
        }

        static func growing(in patch: [Swift.UInt8], prefix: Swift.String) -> Swift.Set<Swift.String> {
            var added: [Swift.String: Swift.Int] = [:]
            var target: Swift.String?
            var header = true
            for line in Swift.String(decoding: patch, as: Swift.UTF8.self).split(whereSeparator: \.isNewline) {
                if line.hasPrefix("diff --git ") {
                    (header, target) = (true, nil)
                } else if line.hasPrefix("@@") {
                    header = false
                } else if header {
                    guard line.hasPrefix("+++ ") || line.hasPrefix("--- ") else { continue }
                    var path = line.dropFirst(4)
                    if path.dropFirst().first == "/" { path = path.dropFirst(2) }
                    if path.last == "\t" { path = path.dropLast() }
                    guard path.hasPrefix(prefix) else { continue }
                    target = self.target(of: Swift.String(path.dropFirst(prefix.count))) ?? target
                } else if let target, let sign = line.first, sign == "+" || sign == "-" {
                    guard !line.dropFirst().allSatisfy(\.isWhitespace) else { continue }
                    added[target, default: 0] += sign == "+" ? 1 : -1
                }
            }
            return Swift.Set(added.filter { $0.value > 0 }.keys)
        }
    }
#endif
