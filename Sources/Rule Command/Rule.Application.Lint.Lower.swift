#if Command
    package import File_System
    package import Git
    package import Git_Client
    package import Rule
    import Rule_Compare

    extension Rule.Application.Lint {
        package struct Lower: Sendable, Equatable {
            package var notes: [Swift.String] = []
            package var said: [Swift.String] = []
        }
    }

    extension Rule.Application.Lint.Lower {
        static var subject: Swift.String { "rule codes lint: compare with lower packages" }

        package static func measure(
            at root: File.Path,
            git: Git.Client,
            fetch: @Sendable (Swift.String) async throws(Rule::Rule.Error) -> Swift.String = Self.read
        ) async -> Self {
            do throws(Rule::Rule.Error) {
                return try await compare(at: root, git: git, fetch: fetch)
            } catch {
                return Self(said: ["\(subject): nothing was compared: \(error)"])
            }
        }

        package static func read(_ location: Swift.String) async throws(Rule::Rule.Error) -> Swift.String {
            let answer = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                try Rule::Rule.Inventory.attempt(location)
            }
            guard let text = answer.text else { throw .unmeasured("census did not answer: \(answer.said)") }
            return text
        }

        private static func compare(
            at given: File.Path,
            git: Git.Client,
            fetch: @Sendable (Swift.String) async throws(Rule::Rule.Error) -> Swift.String
        ) async throws(Rule::Rule.Error) -> Self {
            let root: File.Path
            do throws(File.System.Canonical.Error) {
                root = try File.System.Canonical.resolve(given)
            } catch {
                throw .filesystem("cannot resolve \(given): \(error)")
            }
            let added = try added(at: root, git: git).filter { $0.declaration.words.count >= Rule::Rule.Compare.Candidates.words }
            guard !added.isEmpty else { return Self() }
            guard let resolved = text(of: "Package.resolved", in: root) else {
                throw .unmeasured("there is no Package.resolved, so the packages this one takes are not known; resolve it")
            }
            let pins = try Rule::Rule.Compare.Pins(json: resolved)
            var answers: [Swift.String: Rule::Rule.Compare.Answer] = [:]
            var stale: [Rule::Rule.Repository.Slug: Swift.Bool] = [:]
            var symbols: [Rule::Rule.Repository.Slug: Swift.Set<Swift.String>] = [:]
            var result = Self()
            var candidates: [Rule::Rule.Compare.Candidates] = []
            var passed: Swift.Set<Rule::Rule.Repository.Slug> = []
            for (file, declaration) in added {
                let location = Rule::Rule.Compare.Answer.location(of: declaration.words)
                let answer: Rule::Rule.Compare.Answer
                if let held = answers[location] {
                    answer = held
                } else {
                    answer = try Rule::Rule.Compare.Answer(json: try await fetch(location))
                    answers[location] = answer
                }
                if answer.left > 0 {
                    result.said.append(
                        "\(subject): census cut \(answer.left) matches of \(declaration.words.joined(separator: " ")), "
                            + "so \(declaration.signature) may miss some"
                    )
                }
                var taken: [Rule::Rule.Compare.Candidate] = []
                let words = declaration.words
                for candidate in answer.candidates where candidate.isCallable && candidate.isShipped && candidate.names(words) {
                    guard let pin = pins[candidate.repository] else { continue }
                    if let held = stale[candidate.repository] {
                        if !held { taken.append(candidate) }
                        continue
                    }
                    let older = isOlder(candidate.head, than: pin, in: root, git: git)
                    stale[candidate.repository] = older
                    if older {
                        passed.insert(candidate.repository)
                    } else {
                        taken.append(candidate)
                    }
                }
                var found = Rule::Rule.Compare.Candidates(declaration: declaration, file: file, found: taken)
                let near = Swift.Set(taken.map(\.repository))
                for repository in near.sorted(by: { $0.description < $1.description }) {
                    let types: Swift.Set<Swift.String>
                    if let held = symbols[repository] {
                        types = held
                    } else {
                        types = await Self.types(of: repository, fetch: fetch)
                        symbols[repository] = types
                    }
                    if !types.isDisjoint(with: declaration.references.types) { found.using.insert(repository) }
                }
                if !found.ordered.isEmpty { candidates.append(found) }
            }
            if !passed.isEmpty {
                result.said.append(
                    "\(subject): census's interface is older than the commit taken of \(passed.map(\.description).sorted().joined(separator: ", ")), "
                        + "so \(passed.count == 1 ? "it gives" : "they give") no note"
                )
            }
            result.notes = notes(of: candidates, pins: pins, in: root)
            return result
        }

        private static func types(
            of repository: Rule::Rule.Repository.Slug,
            fetch: @Sendable (Swift.String) async throws(Rule::Rule.Error) -> Swift.String
        ) async -> Swift.Set<Swift.String> {
            do throws(Rule::Rule.Error) {
                return Rule::Rule.Compare.Answer.types(
                    of: try await fetch("https://rule.codes/packages/\(repository)/interface.json")
                )
            } catch {
                return []
            }
        }

        static func added(
            at root: File.Path,
            git: Git.Client
        ) throws(Rule::Rule.Error) -> [(file: Git.Path, declaration: Rule::Rule.Compare.Declaration)] {
            let comparison = try Rule.Application.Lint.Comparison(at: root, git: git)
            let prefix: Swift.String
            do throws(Git.Client.Error) {
                prefix = Rule.Application.Lint.folder(of: "\(root)", in: try git.top(at: root))
            } catch {
                throw .unmeasured("cannot read the Git checkout at \(root): \(error)")
            }
            var held: Swift.Set<Swift.String> = []
            for file in comparison.files + comparison.deleted where file.hasPrefix("Sources/") {
                guard let path = Git.Path(rawValue: prefix + file) else { continue }
                let bytes: [Swift.UInt8]?
                do throws(Git.Client.Error) {
                    bytes = try git.contents(of: path, at: comparison.base, in: root)
                } catch {
                    throw .unmeasured("cannot read \(file) as it was at origin/main: \(error)")
                }
                guard let bytes else { continue }
                let source = Rule::Rule.Compare.Source(Swift.String(decoding: bytes, as: Swift.UTF8.self))
                held.formUnion(source.declarations.map(\.key))
            }
            var added: [(file: Git.Path, declaration: Rule::Rule.Compare.Declaration)] = []
            for file in comparison.files where file.hasPrefix("Sources/") && !file.contains("/Generated/") {
                guard let text = text(of: file, in: root), let path = Git.Path(rawValue: file) else { continue }
                for declaration in Rule::Rule.Compare.Source(text).declarations
                where declaration.length >= Rule::Rule.Compare.Declaration.body && !held.contains(declaration.key) {
                    added.append((path, declaration))
                }
            }
            return added
        }

        static func isOlder(
            _ old: Git.Object.ID?,
            than pin: Rule::Rule.Compare.Pins.Pin,
            in root: File.Path,
            git: Git.Client
        ) -> Swift.Bool {
            guard let old, old != pin.revision else { return false }
            do {
                let checkout = root / File.Path(".build/checkouts/\(pin.checkout)")
                guard try git.contains(commit: old, at: checkout) else { return false }
                return try git.ancestor(old, of: pin.revision, at: checkout)
            } catch {
                return false
            }
        }

        private static func notes(
            of candidates: [Rule::Rule.Compare.Candidates],
            pins: Rule::Rule.Compare.Pins,
            in root: File.Path
        ) -> [Swift.String] {
            let ranked = candidates.enumerated().sorted { first, second in
                let ranks = (nearest(first.element), nearest(second.element))
                return ranks.0 != ranks.1 ? ranks.0 < ranks.1 : first.offset < second.offset
            }
            var notes: [Swift.String] = []
            for (_, entry) in ranked {
                for candidate in entry.ordered {
                    guard notes.count < Rule::Rule.Compare.Candidates.push else { return notes }
                    let place = pins[candidate.repository].flatMap { place(of: candidate, in: $0, under: root) }
                    notes.append(
                        "\(entry.file):\(entry.declaration.line):1: note: [compare with] "
                            + "\(entry.declaration.signature): compare with \(candidate.name) in \(candidate.repository) "
                            + "(\(place ?? "module \(candidate.module)")): `\(candidate.declaration)`. "
                            + "Would one call to it leave nothing of this body?"
                    )
                }
            }
            return notes
        }

        private static func nearest(_ entry: Rule::Rule.Compare.Candidates) -> Swift.Int {
            entry.ordered.first.map(entry.rank) ?? Swift.Int.max
        }

        private static func place(
            of candidate: Rule::Rule.Compare.Candidate,
            in pin: Rule::Rule.Compare.Pins.Pin,
            under root: File.Path
        ) -> Swift.String? {
            let folder = "Sources/\(candidate.module.replacing("_", with: " "))"
            guard let base = candidate.path.last else { return nil }
            let owner = candidate.path.dropLast()
            do {
                let checkout = root / File.Path(".build/checkouts/\(pin.checkout)")
                var files: [Swift.String] = []
                try File.Directory(checkout / (try File.Path(folder))).walk.files { file in
                    files.append("\(file.path)")
                    return .continue
                }
                let prefix = "\(checkout)/"
                for path in files.sorted() where path.hasSuffix(".swift") && path.hasPrefix(prefix) {
                    let name = Swift.String(path.dropFirst(prefix.count))
                    guard let text = text(of: name, in: checkout),
                        base == "init" || text.contains(base)
                    else { continue }
                    let declaration = Rule::Rule.Compare.Source(text).declarations.first { declaration in
                        declaration.name == base && declaration.owner.last == owner.last
                            && (declaration.kind == .property || declaration.labels == candidate.labels)
                    }
                    if let declaration { return "\(pin.checkout)/\(name):\(declaration.line)" }
                }
            } catch {
                return nil
            }
            return nil
        }

        private static func text(of file: Swift.String, in root: File.Path) -> Swift.String? {
            do {
                let bytes = try File(root / (try File.Path(file))).read.bytes()
                return Swift.String(decoding: bytes.map(\.bitPattern), as: Swift.UTF8.self)
            } catch {
                return nil
            }
        }
    }
#endif
