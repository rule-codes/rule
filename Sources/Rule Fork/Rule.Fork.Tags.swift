import Process
package import Rule

extension Rule.Fork {
    package struct Tags: Swift.Sendable, Swift.Hashable {
        package var fork: Swift.String
        package var upstream: Swift.String
        package var tags: [Rule.Fork.Tag]
        package var findings: [Rule.Fork.Tag]

        package init(
            fork: Swift.String,
            upstream: Swift.String,
            tags: [Rule.Fork.Tag],
            reachable: (Swift.String) -> Swift.Bool
        ) {
            self.fork = fork
            self.upstream = upstream
            self.tags = tags.sorted { $0.name < $1.name }
            self.findings = self.tags.filter { reachable($0.commit) }
        }
    }
}

extension Rule.Fork.Tags {
    package func message(_ finding: Rule.Fork.Tag) -> Swift.String {
        "\(fork): the tag \(finding.name) is on \(finding.commit), a commit of the history of \(upstream)"
    }

    package var report: Swift.String {
        let lines = findings.map(message)
        let count = "\(fork): \(tags.count) tags, \(findings.count) on the history of \(upstream)"
        return (lines + [count]).joined(separator: "\n")
    }
}

extension Rule.Fork.Tags {
    package init(fork: Swift.String, upstream: Swift.String, work: Swift.String) throws(Rule.Error) {
        try Self.git(["init", "--bare", "--quiet", work], as: "make a bare repository at \(work)")
        try Self.git(
            ["-C", work, "fetch", "--quiet", "--no-tags", fork, "+refs/tags/*:refs/fork/tags/*"],
            as: "fetch the tags of \(fork)"
        )
        try Self.git(
            [
                "-C", work, "fetch", "--quiet", "--no-tags", upstream,
                "+refs/heads/*:refs/upstream/heads/*", "+refs/tags/*:refs/upstream/tags/*",
            ],
            as: "fetch the history of \(upstream)"
        )
        let listed = try Self.git(
            ["-C", work, "for-each-ref", "--format=%(refname:strip=3)%09%(objectname)%09%(*objectname)", "refs/fork/tags"],
            as: "list the tags of \(fork)"
        )
        let tags = listed.split(separator: "\n").compactMap { line -> Rule.Fork.Tag? in
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(Swift.String.init)
            guard fields.count == 3 else { return nil }
            return Rule.Fork.Tag(name: fields[0], commit: fields[2].isEmpty ? fields[1] : fields[2])
        }
        let history = try Self.git(
            ["-C", work, "rev-list", "--glob=refs/upstream"],
            as: "list the history of \(upstream)"
        )
        let commits = Swift.Set(history.split(separator: "\n").map(Swift.String.init))
        self.init(fork: fork, upstream: upstream, tags: tags, reachable: { commits.contains($0) })
    }

    @discardableResult
    static func git(_ arguments: [Swift.String], as step: Swift.String) throws(Rule.Error) -> Swift.String {
        let output: Process.Output
        do throws(Process.Error) {
            output = try Process.Spawn.run(
                .init(executable: "git", arguments: arguments, stdout: .pipe, stderr: .pipe)
            )
        } catch {
            throw .process("cannot \(step): git did not start: \(error)")
        }
        let printed = Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
        guard output.status == .exited(code: 0) else {
            let said = Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self)
            throw .repository("cannot \(step):\n\(printed)\(said)")
        }
        return printed
    }
}
