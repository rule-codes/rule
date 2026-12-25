#if Command
    import File_System
    import Git
    import JSON
    import Process
    import Rule
    import Rule_Source
    import Rule_Source_Policy
    import Rule_Source_Workspace
    import Source_Report

    extension Rule.CI.Command.Source {
        enum Baseline {}
    }

    extension Rule.CI.Command.Source.Baseline {
        static func revision(
            for revision: Swift.String,
            of repository: Rule::Rule.Repository.Slug,
            from address: Swift.String? = nil,
            pause: Swift.Duration = .seconds(5)
        ) async throws(Rule.Error) -> Swift.String? {
            let address = address ?? Self.address(of: repository)
            let parents = try await Self.again(pause: pause) { () async throws(Rule.Error) in
                try await Self.scratch(for: "the parents of \(revision) of \(repository)") { root throws(Rule.Error) in
                    try Self.parents(of: revision, from: address, at: root)
                }
            }
            guard let baseline = parents.first else { return nil }
            return baseline == revision ? nil : baseline
        }

        static func address(of repository: Rule::Rule.Repository.Slug) -> Swift.String {
            "https://github.com/\(repository).git"
        }

        static func parents(of revision: Swift.String, from address: Swift.String, at root: Swift.String) throws(Rule.Error) -> [Swift.String] {
            let what = "the parents of \(revision)"
            _ = try Self.git(["init", "--quiet", root], for: what)
            _ = try Self.git(["-C", root, "fetch", "--quiet", "--depth", "1", "--filter=tree:0", address, revision], for: what)
            let commit = try Self.git(["-C", root, "cat-file", "commit", revision], for: what)
            return commit.split(separator: "\n", omittingEmptySubsequences: false)
                .prefix { !$0.isEmpty }
                .filter { $0.hasPrefix("parent ") }
                .map { Swift.String($0.dropFirst("parent ".count)) }
        }

        private static func git(_ arguments: [Swift.String], for what: Swift.String) throws(Rule.Error) -> Swift.String {
            let output: Process.Output
            do throws(Process.Error) {
                output = try Process.Spawn.run(
                    .init(executable: "/usr/bin/env", arguments: ["git"] + arguments, stdout: .pipe, stderr: .pipe)
                )
            } catch {
                throw .filesystem("cannot run git for \(what): \(error)")
            }
            guard case .exited(0) = output.status else {
                let message = Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self)
                if Self.unreachable(message) { throw .unmeasured("git could not reach the remote for \(what): \(message)") }
                throw .filesystem("git did not give \(what): \(message)")
            }
            return Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
        }

        static func unreachable(_ said: Swift.String) -> Swift.Bool {
            ["unable to access", "Could not resolve host", "timed out", "RPC failed", "early EOF", "Connection reset", "Connection refused"]
                .contains { said.contains($0) }
        }

        static func again<Value: Swift.Sendable>(
            pause: Swift.Duration,
            clock: some Swift.Clock<Swift.Duration> = Swift.ContinuousClock(),
            _ body: () async throws(Rule.Error) -> Value
        ) async throws(Rule.Error) -> Value {
            var tried = 0
            while true {
                tried += 1
                do throws(Rule.Error) {
                    return try await body()
                } catch {
                    guard case .unmeasured(let message) = error else { throw error }
                    guard tried < Rule.Inventory.attempts else { throw .unmeasured("\(message) (\(tried) attempts)") }
                }
                do { try await clock.sleep(for: pause * tried) } catch {}
            }
        }

        private static func scratch<Value: Swift.Sendable>(
            for what: Swift.String,
            _ body: @escaping @Sendable (Swift.String) throws(Rule.Error) -> Value
        ) async throws(Rule.Error) -> Value {
            let anchor: File.Path
            do throws(File.Path.Error) {
                anchor = try File.Path.Temporary.deterministic(prefix: "rule-source-baseline", key: "", suffix: "")
            } catch {
                throw .filesystem("cannot resolve a temporary directory: \(error)")
            }
            let directory: File.Directory
            do throws(File.Path.Temporary.Error) {
                directory = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-source-baseline-"))
            } catch {
                throw .filesystem("cannot mint a directory for \(what): \(error)")
            }
            defer {
                do throws(File.System.Delete.Error) {
                    if directory.stat.exists { try directory.delete.recursive() }
                } catch {}
            }
            let root = "\(directory.path)"
            return try await Rule.Application.Compose.blocking { () throws(Rule.Error) in try body(root) }
        }

        static func counts(
            of repository: Rule::Rule.Repository.Slug,
            at baseline: Swift.String,
            head: Swift.String,
            bundle: Rule.Source.Bundle,
            measurer: Swift.String,
            xcodeApplication: Swift.String?,
            tools: File.Directory?,
            linter: Rule.Source.Application.Executable,
            standing: Rule.Repository.Standing?
        ) async throws(Rule.Error) -> [Swift.String: Swift.Int]? {
            if let kept = Rule.CI.Command.Source.Record.counts(
                of: repository,
                at: baseline,
                measurer: measurer,
                in: tools
            ) {
                return kept
            }
            guard
                let measured = try await Self.measure(
                    repository,
                    at: baseline,
                    head: head,
                    bundle: bundle,
                    xcodeApplication: xcodeApplication,
                    tools: tools,
                    linter: linter,
                    standing: standing
                )
            else { return nil }
            Rule.CI.Command.Source.Record.keep(measured, of: repository, at: baseline, measurer: measurer, in: tools)
            return measured
        }

        private static func measure(
            _ repository: Rule::Rule.Repository.Slug,
            at baseline: Swift.String,
            head: Swift.String,
            bundle: Rule.Source.Bundle,
            xcodeApplication: Swift.String?,
            tools: File.Directory?,
            linter: Rule.Source.Application.Executable,
            standing: Rule.Repository.Standing?
        ) async throws(Rule.Error) -> [Swift.String: Swift.Int]? {
            let anchor: File.Path
            do throws(File.Path.Error) {
                anchor = try File.Path.Temporary.deterministic(prefix: "rule-source-baseline", key: "", suffix: "")
            } catch {
                throw .filesystem("cannot resolve a temporary directory: \(error)")
            }
            let directory: File.Directory
            do throws(File.Path.Temporary.Error) {
                directory = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-source-baseline-"))
            } catch {
                throw .filesystem("cannot mint a directory for the baseline checkout: \(error)")
            }
            defer {
                do throws(File.System.Delete.Error) {
                    if directory.stat.exists { try directory.delete.recursive() }
                } catch {}
            }
            let root = "\(directory.path)"
            try await Self.again(pause: .seconds(5)) { () async throws(Rule.Error) in
                try await Rule.Application.Compose.blocking { () throws(Rule.Error) in
                    try Self.checkout(baseline, of: repository, at: root)
                }
            }
            try Self.link(dependenciesOf: head, into: root)
            let report: Rule::Rule.Source.Report
            do throws(Rule.Error) {
                guard let commit = Git.Object.ID(rawValue: baseline) else {
                    throw .configuration("the baseline \(baseline) is not a commit")
                }
                let subject = try Rule.Source.Workspace.subject(repository: repository, revision: commit, root: root)
                let application = Rule.Source.Application(standing: standing)
                let preparation = try await application.prepare(
                    subject: subject,
                    xcodeApplication: xcodeApplication,
                    tools: tools,
                    linter: linter
                )
                let measured = try await application.measure(subject: subject, bundle: bundle, preparation: preparation)
                do throws(JSON.Error) {
                    report = try .deserialize(JSON.parse(Swift.type(of: measured).serialize(measured).serialize(keys: true ? .sorted : .preserved)))
                } catch {
                    throw .configuration("baseline report serialization did not parse: \(error)")
                }
            } catch {
                return nil
            }
            if case .unmeasured = Rule::Rule.Source.Report.Status(report, expected: report.commitment) { return nil }
            return Rule.CI.Command.Source.Ratchet.counts(report)
        }

        static func link(dependenciesOf head: Swift.String, into root: Swift.String) throws(Rule.Error) {
            guard !head.isEmpty else { return }
            var sources: [Swift.String] = []
            var linked: Swift.Set<Swift.String> = []
            for directory in ["\(head)/.build/checkouts", "\(head)/.."] {
                let names: [Swift.String]
                do throws(Rule.Error) { names = try Rule.Application.Sweep.Graph.entries(of: directory) } catch { continue }
                for name in names.sorted() where !name.hasPrefix(".") {
                    let path = "\(directory)/\(name)"
                    let manifest: File.Path
                    do throws(Rule.Error) { manifest = try Rule.Application.Compose.path("\(path)/Package.swift") } catch { continue }
                    guard File.System.Stat.exists(at: manifest), linked.insert(name).inserted else { continue }
                    sources.append(path)
                }
            }
            guard !sources.isEmpty else { return }
            let checkouts = "\(root)/.build/checkouts"
            _ = try Self.run(["mkdir", "-p", checkouts], for: "the dependencies of \(head)")
            for source in sources {
                let name = source.split(separator: "/").last.map(Swift.String.init) ?? source
                _ = try Self.run(["ln", "-s", source, "\(checkouts)/\(name)"], for: "the dependencies of \(head)")
            }
        }

        private static func run(_ arguments: [Swift.String], for what: Swift.String) throws(Rule.Error) -> Swift.String {
            let output: Process.Output
            do throws(Process.Error) {
                output = try Process.Spawn.run(.init(executable: "/usr/bin/env", arguments: arguments, stdout: .pipe, stderr: .pipe))
            } catch {
                throw .filesystem("cannot link \(what): \(error)")
            }
            guard case .exited(0) = output.status else {
                throw .filesystem("cannot link \(what): \(Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self))")
            }
            return Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
        }

        private static func checkout(
            _ baseline: Swift.String,
            of repository: Rule::Rule.Repository.Slug,
            at root: Swift.String
        ) throws(Rule.Error) {
            for arguments in [
                ["init", "--quiet", root],
                ["-C", root, "fetch", "--quiet", "--depth", "1", Self.address(of: repository), baseline],
                ["-C", root, "checkout", "--quiet", "--detach", baseline],
            ] {
                _ = try Self.git(arguments, for: "baseline \(baseline) of \(repository)")
            }
        }

        static func overruns(
            repository: Rule::Rule.Repository.Slug,
            revision: Swift.String,
            head: Swift.String,
            counts: [Swift.String: Swift.Int],
            bundle: Rule.Source.Bundle,
            measurer: Swift.String,
            xcodeApplication: Swift.String?,
            tools: File.Directory?,
            linter: Rule.Source.Application.Executable,
            standing: Rule.Repository.Standing?
        ) async throws(Rule.Error) -> (failing: [Swift.String], notes: [Swift.String]) {
            guard let baseline = try await Self.revision(for: revision, of: repository) else {
                return ([], ["ratchet: \(repository) has no earlier commit to compare with"])
            }
            guard
                let before = try await Self.counts(
                    of: repository,
                    at: baseline,
                    head: head,
                    bundle: bundle,
                    measurer: measurer,
                    xcodeApplication: xcodeApplication,
                    tools: tools,
                    linter: linter,
                    standing: standing
                )
            else {
                return ([], ["ratchet: baseline \(baseline.prefix(7)) of \(repository) could not be measured; nothing was compared"])
            }
            let failing = Rule.CI.Command.Source.Ratchet.overruns(
                repository: "\(repository)",
                counts: counts,
                baseline: before,
                at: baseline
            )
            return (failing, failing.isEmpty ? ["ratchet: no rule has more findings than at \(baseline.prefix(7))"] : [])
        }
    }
#endif
