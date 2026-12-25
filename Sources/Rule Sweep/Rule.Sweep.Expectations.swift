#if Command
    package import Git
    package import Git_Client
    package import Path
    package import Rule
    internal import Package

    extension Rule.Sweep {
        package enum Expectations {}
    }

    extension Rule.Sweep.Expectations {
        package static func reading(
            in directory: Path::Path,
            after start: Git.Object.ID,
            through end: Git.Object.ID,
            client: Git.Client = Git.Client()
        ) throws(Git.Client.Error) -> Rule.Sweep.Expectations.Reading {
            func contents(_ file: Git::Git.Path, at commit: Git.Object.ID) -> Swift.String? {
                do {
                    return try client.contents(of: file, at: commit, in: directory).map { Swift.String(decoding: $0, as: UTF8.self) }
                } catch {
                    return nil
                }
            }
            func read(_ text: Swift.String, at commit: Git.Object.ID) -> Swift.String? {
                Git::Git.Path(rawValue: text).flatMap { contents($0, at: commit) }
            }
            func listing(under folder: Git::Git.Path, at commit: Git.Object.ID) -> [Swift.String] {
                entries(contents(folder, at: commit) ?? "").flatMap { line -> [Swift.String] in
                    if line.hasSuffix("/") {
                        return Git::Git.Path(rawValue: Swift.String(line.dropLast())).map { listing(under: folder.appending($0), at: commit) } ?? []
                    }
                    return line.hasSuffix(".swift") ? ["\(folder)/\(line)"] : []
                }
            }
            var losses: [(commit: Git.Commit, loss: Loss)] = []
            var files: Swift.Set<Git::Git.Path> = []
            for commit in try client.commits(after: start, through: end, at: directory) {
                guard let parent = try client.parent(of: commit.id, at: directory) else { continue }
                let patch = Swift.String(decoding: try client.patch(of: commit.id, at: directory), as: UTF8.self)
                let changes = Change.parse(patch)
                files.formUnion(changes.lazy.filter(\.isTest).map(\.path))
                losses += Self.losses(
                    of: changes,
                    before: { read($0, at: parent) },
                    after: { read($0, at: commit.id) },
                    standing: { listing(under: "Tests", at: commit.id) },
                    sources: { listing(under: "Sources", at: commit.id) },
                    folders: { Self.entries(contents("Sources", at: commit.id) ?? "") }
                )
                .map { (commit, $0) }
            }
            func counts(at commit: Git.Object.ID) -> [Check.Key: Swift.Int] {
                files.reduce(into: [:]) { counts, file in
                    for test in Self.tests(in: contents(file, at: commit) ?? "", file: file) {
                        for check in test.checks + test.arguments { counts[check.key(), default: 0] += 1 }
                    }
                }
            }
            let first = counts(at: start)
            let last = counts(at: end)
            return Reading(
                losses: losses.filter { _, loss in
                    loss.keys.isEmpty || loss.keys.contains { last[$0, default: 0] < first[$0, default: 0] }
                },
                gained: Swift.Set(last.lazy.filter { $0.value > first[$0.key, default: 0] }.map(\.key))
            )
        }

        package static func findings(
            of commit: Git.Commit,
            patch: Swift.String,
            before: (Swift.String) -> Swift.String?,
            after: (Swift.String) -> Swift.String?,
            standing: () -> [Swift.String] = { [] },
            sources: () -> [Swift.String] = { [] },
            folders: () -> [Swift.String] = { [] }
        ) -> [Rule.Sweep.Expectations.Finding] {
            losses(of: Change.parse(patch), before: before, after: after, standing: standing, sources: sources, folders: folders).map { Finding($0, of: commit) }
        }

        static func losses(
            of changes: [Change],
            before: (Swift.String) -> Swift.String?,
            after: (Swift.String) -> Swift.String?,
            standing files: () -> [Swift.String] = { [] },
            sources: () -> [Swift.String] = { [] },
            folders: () -> [Swift.String] = { [] }
        ) -> [Loss] {
            guard changes.contains(where: { $0.isTest || $0.isReference }) else { return [] }
            var old: [Test] = []
            var new: [Test] = []
            var earlier = Declared()
            var later = Declared()
            for change in changes {
                if change.isTest {
                    old += tests(in: before(change.path.description) ?? "", file: change.path)
                    new += tests(in: after(change.path.description) ?? "", file: change.path)
                } else if change.isSource {
                    earlier.merge(Declared(before(change.path.description) ?? ""))
                    later.merge(Declared(after(change.path.description) ?? ""))
                }
            }
            var standing = Standing()
            var comparison = Comparison(before: old, after: new, earlier: earlier, later: later, standing: standing)
            if !comparison.losses().isEmpty {
                let touched = Swift.Set(changes.map(\.path))
                for path in files().compactMap(Git::Git.Path.init(rawValue:)) where !touched.contains(path) && Change(path: path).isTest {
                    standing.tests += tests(in: after(path.description) ?? "", file: path)
                }
                for path in sources() where !touched.contains(where: { $0.description == path }) { standing.declare(after(path) ?? "") }
                standing.untouched = standing.declared
                for change in changes where change.isSource { standing.declare((before(change.path.description) ?? "") + "\n" + (after(change.path.description) ?? "")) }
                let sources = changes.filter(\.isSource)
                let kept = Swift.Set(sources.filter { after($0.path.description) != nil }.map(\.name))
                standing.gone = Swift.Set(sources.filter { after($0.path.description) == nil }.map(\.name)).subtracting(kept)
                let folders = Swift.Set(folders().filter { $0.hasSuffix("/") }.map { Swift.String($0.dropLast()) })
                standing.gone.formUnion(
                    sources.lazy.compactMap(\.target).filter { !folders.isEmpty && !folders.contains($0) }
                        .map { Package::Package.Module(of: $0).name }
                )
                comparison = Comparison(before: old, after: new, earlier: earlier, later: later, standing: standing)
            }
            return comparison.losses() + references(of: changes, changed: comparison.changed, before: before, after: after)
        }

        private static func entries(_ listing: Swift.String) -> [Swift.String] {
            listing.split(separator: "\n").dropFirst().map(Swift.String.init)
        }

        private static func references(
            of changes: [Change],
            changed: Swift.Set<Swift.String>,
            before: (Swift.String) -> Swift.String?,
            after: (Swift.String) -> Swift.String?
        ) -> [Loss] {
            let references = changes.filter(\.isReference)
            let written = Swift.Set(references.compactMap { after($0.path.description) })
            return references.compactMap { change in
                guard let old = before(change.path.description), !written.contains(old) else { return nil }
                let name = Name.reference(change.path)
                let folder = change.folders.prefix { $0 != "__Snapshots__" }.joined(separator: "/")
                let file = folder + "/" + (change.folders.last ?? "") + ".swift"
                let tests = Git::Git.Path(rawValue: file).flatMap { path in after(path.description).map { Self.tests(in: $0, file: path) } } ?? []
                if after(change.path.description) == nil, !tests.contains(where: { Self.letters($0.name) == Self.letters(name) }) { return nil }
                let isChanged = tests.isEmpty ? !changed.isEmpty : tests.contains { !$0.names.isDisjoint(with: changed) }
                return isChanged ? nil : Loss(file: change.path, line: 1, kind: .reference, test: name, keys: [])
            }
        }

        private static func letters(_ name: Swift.String) -> Swift.String { name.lowercased().filter { $0.isLetter || $0.isNumber } }
    }
#endif
