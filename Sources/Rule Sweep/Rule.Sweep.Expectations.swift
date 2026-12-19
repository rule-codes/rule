package import Git
package import Path
package import Rule

extension Rule.Sweep {
    package enum Expectations {}
}

extension Rule.Sweep.Expectations {
    package static func findings(
        in directory: Path::Path,
        after start: Git.Object.ID,
        through end: Git.Object.ID,
        client: Git.Client = Git.Client()
    ) throws(Git.Client.Error) -> [Rule.Sweep.Expectations.Finding] {
        var findings: [Finding] = []
        for commit in try client.commits(after: start, through: end, at: directory) {
            let patch = Swift.String(decoding: try client.patch(of: commit.id, at: directory), as: UTF8.self)
            let parent = try client.parent(of: commit.id, at: directory)
            var before: [Swift.String: Swift.String?] = [:]
            var after: [Swift.String: Swift.String?] = [:]
            findings += Self.findings(
                of: commit,
                patch: patch,
                before: { file in
                    if let known = before[file] { return known }
                    var text: Swift.String?
                    if let parent {
                        do { text = try client.contents(of: try Git.Path(file), at: parent, in: directory).map { Swift.String(decoding: $0, as: UTF8.self) } } catch {}
                    }
                    before[file] = text
                    return text
                },
                after: { file in
                    if let known = after[file] { return known }
                    var text: Swift.String?
                    do { text = try client.contents(of: try Git.Path(file), at: commit.id, in: directory).map { Swift.String(decoding: $0, as: UTF8.self) } } catch {}
                    after[file] = text
                    return text
                }
            )
        }
        return findings
    }

    package static func findings(
        of commit: Git.Commit,
        patch: Swift.String,
        before: (Swift.String) -> Swift.String?,
        after: (Swift.String) -> Swift.String?
    ) -> [Rule.Sweep.Expectations.Finding] {
        let files = Rule.Sweep.Expectations.Change.parse(patch)
        var added: [Swift.String: Swift.Int] = [:]
        var removed: [Swift.String: Swift.Int] = [:]
        for file in files where file.tested {
            for hunk in file.hunks {
                for line in hunk.added { added[line.key, default: 0] += 1 }
                for line in hunk.removed { removed[line.key, default: 0] += 1 }
            }
        }
        var found: [(file: Swift.String, line: Swift.Int, kind: Kind, side: Side)] = []
        for file in files {
            if file.reference {
                if !file.created { found.append((file.path, file.hunks.first?.start ?? 0, .reference, .before)) }
                continue
            }
            guard file.tested else { continue }
            for hunk in file.hunks {
                var gone = hunk.removed.filter { line in
                    line.relevant && !Self.take(line.key, from: &added)
                }
                var new = hunk.added.filter { line in
                    line.relevant && !Self.take(line.key, from: &removed)
                }
                for old in gone where old.tolerance != nil {
                    guard let index = new.firstIndex(where: { $0.tolerance?.name == old.tolerance?.name }) else { continue }
                    let replacement = new.remove(at: index)
                    gone.removeAll { $0.number == old.number }
                    if let wider = replacement.tolerance?.value, let narrower = old.tolerance?.value, wider > narrower {
                        found.append((file.path, replacement.number, .tolerance, .after))
                    }
                }
                var paired: Swift.Set<Swift.Int> = []
                for old in gone {
                    guard let kind = Kind.removals.first(where: old.holds) else { continue }
                    if let index = new.indices.first(where: { !paired.contains($0) && new[$0].holds(kind) }) {
                        paired.insert(index)
                    } else {
                        found.append((file.path, old.number, kind, .before))
                    }
                }
                var spent: Swift.Set<Swift.Int> = []
                for line in new {
                    guard let kind = Kind.additions.first(where: line.holds) else { continue }
                    if let index = gone.indices.first(where: { !spent.contains($0) && gone[$0].holds(kind) }) {
                        spent.insert(index)
                    } else {
                        found.append((file.path, line.number, kind, .after))
                    }
                }
            }
        }
        let message = commit.message.lowercased()
        return found.map { item in
            let test: Swift.String
            switch item.kind {
            case .reference:
                test = Rule.Sweep.Expectations.Name.reference(item.file)

            default:
                let text = (item.side == .before ? before(item.file) : after(item.file)) ?? ""
                test = Rule.Sweep.Expectations.Name.test(at: item.line, kind: item.kind, in: text)
            }
            let named = Rule.Sweep.Expectations.Name.candidates(file: item.file, test: test).contains { message.contains($0.lowercased()) }
            return Finding(commit: commit.id.description, file: item.file, line: item.line, kind: item.kind, test: test, named: named)
        }
    }

    static func take(_ key: Swift.String, from counts: inout [Swift.String: Swift.Int]) -> Swift.Bool {
        guard let count = counts[key], count > 0 else { return false }
        counts[key] = count - 1
        return true
    }
}
