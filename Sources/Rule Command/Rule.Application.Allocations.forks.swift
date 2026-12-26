#if Command
    import Byte
    import Console
    import File_System
    import Git
    import Rule
    import Rule_Composition
    import Rule_Counted
    import Rule_Source_Workspace
    import Rule_Sweep
    internal import NIST_FIPS_180

    extension Rule.Application.Allocations {
        static let forks = "rule-forks"

        func baseline(of countings: [Counting], source: Source) async -> Rule::Rule.Counted.Baseline? {
            var stated = ""
            do throws(Rule::Rule.Error) {
                let remote = try await Rule.Application.Sweep.Lint.run(["git", "-C", source.checkout ?? ".", "remote", "get-url", "origin"])
                guard remote.code == 0,
                    let repository = Rule::Rule.Source.Workspace.repository(remote: Swift.String(remote.out.filter { !$0.isWhitespace })),
                    !inventory.isEmpty || "\(repository)".hasPrefix("\(Self.forks)/")
                else { return nil }
                stated = "rule.codes' inventory cannot be read"
                guard let row = try await Rule.Inventory.obtain(inventory)["\(repository)"], row.kind == "fork" else { return nil }
                guard let upstream = row.upstream, let commit = row.baseline else {
                    return .init(commit: nil, unavailable: "rule.codes' inventory states no upstream and baseline of \(repository)")
                }
                stated = "the original at \(commit) cannot be counted"
                return try await original(of: upstream, at: commit, beside: countings, source: source)
            } catch {
                let reason = stated.isEmpty ? "\(error)" : "\(stated): \(error)"
                Console.Output.error("rule codes allocations: \(reason)\n")
                return .init(commit: nil, unavailable: reason)
            }
        }

        private func original(
            of upstream: Swift.String,
            at commit: Swift.String,
            beside countings: [Counting],
            source: Source
        ) async throws(Rule::Rule.Error) -> Rule::Rule.Counted.Baseline {
            let object = Git::Git.Object.ID(rawValue: commit)
            let name = Rule::Rule.Counted.Scratch.identity(of: upstream)
            let fork = source.checkout ?? "."
            let folder = baselines.isEmpty ? "\(build)/baselines" : baselines
            let kept = "\(folder)/\(name)-\(commit)-\(try await key(countings, source: source)).json"
            if let text = Rule.CI.Command.text(atPath: kept), let found = Rule::Rule.Counted.Baseline(kept: text, commit: object) {
                return found
            }
            let checkout = "\(build)/originals/\(name)"
            try Rule.Application.Fork.fetch(upstream, commit: commit, to: checkout)
            var (read, originals) = try gathered(at: try Rule.Application.Rename.resolved(checkout).description, written: fork)
            let targets = Swift.Set(countings.map(\.library.target))
            originals = originals.filter { targets.contains($0.library.target) }
            let settled = try await settled(&originals, source: read, scratch: "\(build)/comparisons")
            guard case .ran = settled else {
                return .init(commit: object, unavailable: "the original at \(commit) does not build or run here")
            }
            var found = Rule::Rule.Counted.Baseline(commit: object)
            for counting in originals {
                let target = counting.library.target
                for (declaration, reason, _) in counting.uncounted {
                    found.reasons[.init(target: target, call: declaration)] = reason
                }
                for declaration in counting.absent {
                    found.reasons[.init(target: target, call: declaration)] = "not on this platform"
                }
                for result in counting.results {
                    found.counts[.init(target: target, call: result.call)] = result.count
                }
            }
            try Self.create(folder)
            try Rule.Application.Compose.write(found.kept + "\n", at: kept)
            return found
        }

        private func key(_ countings: [Counting], source: Source) async throws(Rule::Rule.Error) -> Swift.String {
            let version = try await Rule.Application.Sweep.Lint.run(["swift", "--version"])
            var parts = [
                version.out,
                Rule.Application.Sweep.Measuring.check(.allocations, [Rule.Application.Compose.platformName]),
                "\(limit)",
            ]
            let root = source.checkout ?? "."
            var files = countings.flatMap(\.written).sorted()
            let values = "\(root)/\(Rule::Rule.Counted.values)"
            if File(try Rule.Application.Compose.path(values)).stat.isFile { files.append(values) }
            for file in files {
                parts.append(Self.basename(file))
                parts.append(try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file)))
            }
            let digest = NIST.FIPS.`180`.SHA256.digest(parts.joined(separator: "\u{0}").utf8.map(Byte.init(_:))).hex
            return Swift.String(digest.prefix(16))
        }
    }
#endif
