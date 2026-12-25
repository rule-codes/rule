#if Command
    package import Command
    import Git
    import Git_Client
    import Package_Manager_Model
    import Product_Macro
    package import Rule
    import Rule_Composition
    import Rule_Fork
    import Version

    extension Rule.Application.Fork {
        @Memberwise
        package struct Follow: Sendable, Command::Command.`Protocol` {
            package var tag: Swift.String = ""
            package var work: Swift.String = ""
            package var inventory: Swift.String = ""
        }
    }

    extension Rule.Application.Fork.Follow {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "follow",
                abstract: "Take a new tag of the upstream into a fork: its tests, and the fork's sources.",
                discussion: """
                    Run it in the checkout of a fork. The fork's row in rule.codes' inventory, found by origin's address, \
                    names its upstream and the version it matches. The command compares three states of each file: the \
                    upstream's at that version, the upstream's at the tag, and the fork's. A file under a test target of the \
                    upstream, and a file of the upstream elsewhere under Tests that the fork still has, becomes the \
                    upstream's at the tag, also where the fork had changed it. A file the fork replaced, added or removed \
                    stays as the fork has it. A file the fork left unchanged becomes the upstream's, and so does a file that \
                    is new under a target or under Tests. A new file that belongs to no target is named and not taken. A file \
                    the upstream deleted is named; it goes where the fork had left it unchanged and where it is a test. No \
                    manifest is changed: the command prints what the upstream changed in its own, for the session to apply. \
                    The result is one merge commit on the current branch, whose parents are the fork's head and the tag's \
                    commit, so no history is rewritten. No tag of the upstream is brought in, nothing is pushed, and census \
                    is not changed. The tag may be given with or without a leading v. The command refuses a checkout that is \
                    not clean or not complete, a tag the upstream has not, and a tag that is not newer than the version the \
                    fork matches; the checkout is then as it was.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.work,
                    name: .long(.literal("work")),
                    placeholder: "directory",
                    help: .init(abstract: "Where the fork gets a directory for the upstream's two manifests (default: under TMPDIR).")
                )
                Command::Command.Option(
                    \.inventory,
                    name: .long(.literal("inventory")),
                    placeholder: "path",
                    help: .init(abstract: Rule.Inventory.help)
                )
                Command::Command.Positional<Self, Swift.String>(
                    \.tag,
                    name: "tag",
                    placeholder: "tag",
                    help: .init(abstract: "The upstream's tag to follow.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            for line in try await follow(".") { print(line) }
        }
    }

    extension Rule.Application.Fork.Follow {
        func follow(_ directory: Swift.String) async throws(Rule::Rule.Error) -> [Swift.String] {
            let (subject, checkout) = try await Rule.Application.Fork.subject(of: directory, inventory: inventory)
            try Self.check(checkout)
            guard Self.isNewer(tag, than: subject.matches) else {
                throw .configuration("\(subject.repository) matches \(subject.matches) already, and \(tag) is not newer")
            }
            let work = try Rule.Application.Fork.work(self.work, tool: "follow", for: subject.repository.description)
            defer { for name in ["index", "before", "after"] { Rule.Application.Sweep.remove("\(work)/\(name)") } }
            let git = Checkout(root: checkout, index: "\(work)/index")
            let base = try await git.commit(at: subject.matches, of: subject.upstream)
            let tagged = try await git.commit(at: tag, of: subject.upstream)
            guard try await git.isRelated(tagged, to: subject.revision.description) else {
                throw .repository("\(checkout) shares no commit with \(subject.upstream), so it is no fork of it that can follow a tag")
            }
            let (old, new) = (try await git.files(at: base), try await git.files(at: tagged))
            let before = try await git.manifest(at: base, among: old, into: "\(work)/before")
            let after = try await git.manifest(at: tagged, among: new, into: "\(work)/after")
            let fork = try await git.files(at: subject.revision.description)
            let follow = Rule::Rule.Fork.Follow(
                fork: fork,
                from: old,
                to: new,
                folders: .init(before, holding: Swift.Array(old.keys)).union(.init(after, holding: Swift.Array(new.keys)))
            )
            var lines = ["rule codes fork follow: \(subject.repository) from \(subject.upstream) \(subject.matches) to \(tag), commit \(tagged)"]
            lines += follow.report(renamed: try await git.renames(from: base, to: tagged))
            let manifest = try await Self.manifest(from: before, to: after, git: git, base: base, tagged: tagged)
            lines += manifest.isEmpty ? ["the upstream's manifest: no change"] : manifest
            let sides = follow.sides(of: new)
            lines.append("files after it: \(follow.tree.count), of which \(sides.upstream) are the upstream's at \(tag) and \(sides.fork) the fork's own")
            if follow.tree == fork, try await git.isAncestor(tagged, of: subject.revision.description) {
                lines.append("the checkout holds all of this already, so no commit was made")
            } else {
                let commit = try await git.merge(tagged, into: subject.revision.description, from: fork, as: follow.tree, message: Self.message(tag, tagged))
                lines.append("made the merge commit \(commit); `git reset --hard \(subject.revision)` takes it back")
            }
            return lines + Self.next(tag: tag, commit: tagged, applying: !manifest.isEmpty)
        }

        private static func check(_ checkout: Swift.String) throws(Rule::Rule.Error) {
            let path = try Rule.Application.Compose.path(checkout)
            let client = Git.Client()
            let shallow: Swift.Bool
            let entries: Swift.Int
            do throws(Git.Client.Error) {
                entries = try client.status(at: path).count
                shallow = try client.shallow(at: path)
            } catch {
                throw .repository("cannot read the Git checkout at \(checkout): \(error)")
            }
            guard entries == 0 else {
                throw .repository("\(checkout) is not clean: \(entries) files are changed or not in Git; commit or remove them first")
            }
            guard !shallow else {
                throw .repository("\(checkout) holds only a part of its history; run `git fetch --unshallow --no-tags origin` first")
            }
        }

        static func isNewer(_ tag: Swift.String, than matched: Swift.String) -> Swift.Bool {
            let (tag, matched) = (plain(tag), plain(matched))
            if let one = Version::Version.Semantic(parsing: tag), let other = Version::Version.Semantic(parsing: matched) { return one > other }
            return Rule.Application.Fork.Grew.newer(tag, than: matched)
        }

        static func plain(_ tag: Swift.String) -> Swift.String {
            tag.hasPrefix("v") ? Swift.String(tag.dropFirst()) : tag
        }

        private static func manifest(
            from before: Package.Manifest.Evaluation,
            to after: Package.Manifest.Evaluation,
            git: Checkout,
            base: Swift.String,
            tagged: Swift.String
        ) async throws(Rule::Rule.Error) -> [Swift.String] {
            let changes = Rule::Rule.Fork.Follow.Manifest(from: before, to: after).changes
            let text = try await git.difference(from: base, to: tagged)
            guard !changes.isEmpty || !text.isEmpty else { return [] }
            var lines = ["the upstream's manifest, not applied here: \(changes.count) changes"] + changes.map { "  \($0)" }
            if !text.isEmpty { lines.append(text) }
            return lines
        }

        static func message(_ tag: Swift.String, _ commit: Swift.String) -> Swift.String {
            """
            Follow the upstream's \(tag)

            Tests, new source files and files this fork had left unchanged are
            the upstream's at \(commit).
            Every file this fork replaced, added or removed stays as it was.
            """
        }

        static func next(tag: Swift.String, commit: Swift.String, applying manifest: Swift.Bool) -> [Swift.String] {
            let steps = [
                "state \(commit) in census as the baseline of the version \(plain(tag))",
                "push",
                "read the fork's check on that push: each gap it names is work on the fork",
            ]
            let all = (manifest ? ["apply the upstream's changes to its manifest to Package.swift, and commit"] : []) + steps
            return ["next:"] + all.enumerated().map { "  \($0.offset + 1). \($0.element)" }
        }
    }
#endif
