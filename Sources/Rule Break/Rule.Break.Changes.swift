#if Command
    package import Git
    internal import Rule

    extension Rule.Break {
        package struct Changes: Sendable, Hashable {
            package var lines: [Swift.String: Swift.Set<Swift.Int>]
            package var whole: Swift.Set<Swift.String>
        }
    }

    extension Rule.Break.Changes {
        package init(diff: Swift.String, untracked: [Swift.String] = []) {
            var lines: [Swift.String: Swift.Set<Swift.Int>] = [:]
            var file: Swift.String?
            for line in diff.split(separator: "\n") {
                if line.hasPrefix("+++ ") {
                    file = line.hasPrefix("+++ b/") ? Swift.String(line.dropFirst(6).prefix { $0 != "\t" }) : nil
                    continue
                }
                guard let file, line.hasPrefix("@@ "), let added = line.split(separator: " ").first(where: { $0.hasPrefix("+") }) else { continue }
                let parts = added.dropFirst().split(separator: ",")
                guard let first = parts.first.flatMap({ Swift.Int($0) }) else { continue }
                let count = parts.count > 1 ? Swift.Int(parts[1]) ?? 1 : 1
                for number in first..<(first + count) { lines[file, default: []].insert(number) }
            }
            self.init(lines: lines, whole: Swift.Set(untracked))
        }

        package func holds(_ file: Git::Git.Path, _ first: Swift.Int, through last: Swift.Int) -> Swift.Bool {
            if whole.contains(file.description) { return true }
            guard let changed = lines[file.description], first <= last else { return false }
            return (first...last).contains { changed.contains($0) }
        }
    }
#endif
