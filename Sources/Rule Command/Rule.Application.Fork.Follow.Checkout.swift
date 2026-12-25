#if Command
    import File_System
    import Git
    import Package_Manager_Model
    import Rule
    import Rule_Composition
    import Rule_Fork

    extension Rule.Application.Fork.Follow {
        struct Checkout: Sendable {
            let root: Swift.String
            let index: Swift.String
        }
    }

    extension Rule.Application.Fork.Follow.Checkout {
        typealias File = Rule::Rule.Fork.Follow.File

        static let batch = 200

        private func result(_ arguments: [Swift.String]) async throws(Rule::Rule.Error) -> (code: Swift.Int, out: Swift.String, err: Swift.String) {
            try await Rule.Application.Sweep.Lint.run(["GIT_INDEX_FILE=\(index)", "git", "-C", root] + arguments)
        }

        @discardableResult
        private func run(_ arguments: [Swift.String]) async throws(Rule::Rule.Error) -> Swift.String {
            let result = try await result(arguments)
            guard result.code == 0 else { throw .repository("git \(arguments.prefix(4).joined(separator: " ")) failed: \(result.err)") }
            return result.out
        }

        private func line(_ arguments: [Swift.String]) async throws(Rule::Rule.Error) -> Swift.String {
            Swift.String(try await run(arguments).prefix { !$0.isWhitespace })
        }

        func commit(at tag: Swift.String, of upstream: Swift.String) async throws(Rule::Rule.Error) -> Swift.String {
            let plain = Rule.Application.Fork.Follow.plain(tag)
            var faults: [Swift.String] = []
            for name in [tag, tag == plain ? "v\(plain)" : plain] {
                let fetched = try await result(["fetch", "--quiet", "--no-tags", "--no-write-fetch-head", upstream, "+refs/tags/\(name):refs/rule/follow"])
                guard fetched.code == 0 else {
                    faults.append(fetched.err)
                    continue
                }
                let commit = try await line(["rev-parse", "--verify", "refs/rule/follow^{commit}"])
                try await run(["update-ref", "-d", "refs/rule/follow"])
                return commit
            }
            guard let other = faults.first(where: { !$0.contains("couldn't find remote ref") }) else {
                throw .repository("\(upstream) has no tag \(plain) or v\(plain)")
            }
            throw .repository("cannot fetch the tag \(tag) of \(upstream): \(other)")
        }

        func isRelated(_ commit: Swift.String, to head: Swift.String) async throws(Rule::Rule.Error) -> Swift.Bool {
            try await result(["merge-base", head, commit]).code == 0
        }

        func isAncestor(_ commit: Swift.String, of head: Swift.String) async throws(Rule::Rule.Error) -> Swift.Bool {
            try await result(["merge-base", "--is-ancestor", commit, head]).code == 0
        }

        func files(at commit: Swift.String) async throws(Rule::Rule.Error) -> [Git.Path: File] {
            let listed = try await run(["ls-tree", "-r", "-z", "--full-tree", commit])
            do throws(Git.Path.Error) {
                return try File.files(listed: listed)
            } catch {
                throw .repository("Git lists a path at \(commit) that it cannot hold: \(error)")
            }
        }

        func renames(from base: Swift.String, to tag: Swift.String) async throws(Rule::Rule.Error) -> [Git.Path: Git.Path] {
            let output = try await run(["diff", "--name-status", "-z", "--find-renames", "--diff-filter=R", "--no-ext-diff", base, tag])
            let fields = output.split(separator: "\0")
            var renames: [Git.Path: Git.Path] = [:]
            for start in stride(from: 0, to: fields.count - 2, by: 3) {
                guard let old = Git.Path(rawValue: Swift.String(fields[start + 1])) else { continue }
                renames[old] = Git.Path(rawValue: Swift.String(fields[start + 2]))
            }
            return renames
        }

        func difference(from base: Swift.String, to tag: Swift.String) async throws(Rule::Rule.Error) -> Swift.String {
            let text = try await run(["diff", "--no-color", "--no-ext-diff", base, tag, "--", "Package.swift", "Package@swift-*.swift"])
            return text.hasSuffix("\n") ? Swift.String(text.dropLast()) : text
        }

        func manifest(
            at commit: Swift.String,
            among files: [Git.Path: File],
            into directory: Swift.String
        ) async throws(Rule::Rule.Error) -> Package.Manifest.Evaluation {
            try Rule.Application.Compose.make(directory)
            for path in files.keys where Rule::Rule.Fork.Follow.isManifest(path) {
                try Rule.Application.Compose.write(try await run(["show", "\(commit):\(path)"]), at: "\(directory)/\(path)")
            }
            return try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                try Rule::Rule.Composition.Member(checkout: File_System::File.Directory(try Rule.Application.Compose.path(directory))).manifest
            }
        }

        func merge(
            _ tag: Swift.String,
            into head: Swift.String,
            from fork: [Git.Path: File],
            as tree: [Git.Path: File],
            message: Swift.String
        ) async throws(Rule::Rule.Error) -> Swift.String {
            try await run(["read-tree", head])
            let removed = fork.keys.filter { tree[$0] == nil }.map { "\($0)" }.sorted()
            for start in stride(from: 0, to: removed.count, by: Self.batch) {
                try await run(["update-index", "--force-remove", "--"] + removed[start..<min(start + Self.batch, removed.count)])
            }
            let taken = tree.filter { fork[$0.key] != $0.value }.sorted { $0.key < $1.key }
            for start in stride(from: 0, to: taken.count, by: Self.batch) {
                let entries = taken[start..<min(start + Self.batch, taken.count)].flatMap { path, file in
                    ["--cacheinfo", "\(file.mode),\(file.object),\(path)"]
                }
                try await run(["update-index", "--add"] + entries)
            }
            let written = try await line(["write-tree"])
            let commit = try await line(["commit-tree", written, "-p", head, "-p", tag, "-m", message])
            let moved = try await Rule.Application.Sweep.Lint.run(["git", "-C", root, "merge", "--quiet", "--ff-only", commit])
            guard moved.code == 0 else { throw .repository("git merge --ff-only \(commit) failed: \(moved.err)") }
            return commit
        }
    }
#endif
