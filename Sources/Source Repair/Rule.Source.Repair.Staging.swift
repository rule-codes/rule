#if Command
    import Git
    extension Rule.Source.Repair {
        package struct Staging: Sendable {
            package let subject: Rule::Rule.Source.Subject
            package let binding: Rule::Rule.Source.Subject.Binding
            package let profile: Rule::Rule.Source.Profile.Digest
            package let sources: Rule::Rule.Source.Files.Digest
            package let files: [Staged.File]
            package let operations: [Operation]
            package let refusals: [Refusal]
            private let engines: Swift.Set<Rule::Rule.Source.Engine.ID>
            private let selectedEvidence: Swift.Set<Rule::Rule.Source.Repair.Evidence.ID>

            package init(
                subject: Rule::Rule.Source.Subject,
                profile: Rule::Rule.Source.Profile.Digest,
                sources: Rule::Rule.Source.Files.Digest,
                measurements: [Rule::Rule.Source.Measurement],
                selection: Rule::Rule.Source.Repair.Selection,
                fileSystem: Disk
            ) throws(Rule::Rule.Source.Reason) {
                var staged: [Git.Path: Staged.File] = [:]
                for relative in subject.paths(of: .swift) {
                    guard staged[relative] == nil else {
                        throw .init(code: "path-collision", detail: relative.description)
                    }
                    switch fileSystem.read(relative.description) {
                    case .success(let contents):
                        staged[relative] = .init(path: relative, contents: contents)

                    case .failure(let reason): throw reason
                    }
                }
                let initial = staged.values.sorted(by: { $0.path < $1.path })
                guard Rule::Rule.Source.Files.digest(initial) == sources else {
                    throw .init(code: "stale-sources", detail: sources.hex)
                }

                if let rules = selection.automaticRules, rules.isEmpty {
                    throw .init(code: "repair-selection", detail: "automatic rule selection is empty")
                }
                var selectedEvidence: Swift.Set<Rule::Rule.Source.Repair.Evidence.ID> = []
                for measurement in measurements {
                    guard case .findings(let findings) = measurement.verdict else { continue }
                    for finding in findings
                    where (selection.automaticRules?.contains(finding.rule) ?? true)
                        && finding.repair == .automatic
                    {
                        selectedEvidence.insert(Self.id(finding))
                    }
                }

                var operations: [Operation] = []
                var refusals: [Refusal] = []
                var affected: Swift.Set<Git.Path> = []
                var observedEvidence: Swift.Set<Rule::Rule.Source.Repair.Evidence.ID> = []
                let sorted = measurements.sorted {
                    (Self.rank($0.engine), $0.engine.token) < (Self.rank($1.engine), $1.engine.token)
                }
                let engines = Swift.Set(sorted.map(\.engine))
                guard engines.count == sorted.count else {
                    throw .init(code: "duplicate-engine", detail: subject.identity)
                }
                for measurement in sorted {
                    guard measurement.subject == subject else {
                        throw .init(code: "stale-subject", detail: measurement.subject.identity)
                    }
                    let suppressions = measurement.suppressions.filter {
                        selectedEvidence.contains(Self.id($0))
                    }
                    if !suppressions.isEmpty {
                        refusals.append(.init(.init(code: "suppression", detail: measurement.engine.token)))
                    }
                    switch measurement.verdict {
                    case .unmeasured(let reasons): refusals.append(contentsOf: reasons.map(Refusal.init))

                    case .notRequested:
                        refusals.append(.init(.init(code: "not-requested", detail: measurement.engine.token)))

                    case .clean:
                        guard !measurement.repairs.contains(where: { selectedEvidence.contains($0.id) })
                        else {
                            refusals.append(.init(.init(code: "non-idempotent", detail: measurement.engine.token)))
                            continue
                        }

                    case .findings: break
                    }
                    for evidence in measurement.repairs
                    where selectedEvidence.contains(evidence.id) {
                        observedEvidence.insert(evidence.id)
                        switch evidence.disposition {
                        case .unchanged:
                            refusals.append(
                                .init(.init(code: "repair-selection", detail: "automatic evidence was unchanged"))
                            )

                        case .refused:
                            refusals.append(
                                .init(.init(code: "repair-selection", detail: "automatic evidence was refused"))
                            )

                        case .edits(let edits):
                            guard edits.count == 1, case .rewrite = edits[0] else {
                                refusals.append(
                                    .init(
                                        .init(
                                            code: "repair-selection",
                                            detail: "automatic evidence was not one rewrite"
                                        )
                                    )
                                )
                                continue
                            }
                            for edit in edits {
                                let operation = try Self.stage(
                                    edit,
                                    root: subject.root,
                                    files: &staged,
                                    affected: &affected
                                )
                                operations.append(operation)
                            }
                        }
                    }
                }
                for id in selectedEvidence.subtracting(observedEvidence).sorted(by: Self.ordered) {
                    refusals.append(
                        .init(
                            .init(
                                code: "repair-selection",
                                detail: "automatic evidence is missing for \(id.rule.token) at \(id.file)"
                            )
                        )
                    )
                }
                self.subject = subject
                self.binding = subject.binding
                self.profile = profile
                self.sources = sources
                self.files = staged.values.sorted(by: { $0.path < $1.path })
                self.operations = operations
                self.refusals = refusals
                self.engines = engines
                self.selectedEvidence = selectedEvidence
            }
        }
    }

    extension Rule.Source.Repair.Staging {

        package func finish(remeasured: [Rule::Rule.Source.Measurement]) -> Rule.Source.Repair.Plan {
            var refusals = self.refusals
            let repeated = Swift.Set(remeasured.map(\.engine))
            if repeated != engines || repeated.count != remeasured.count {
                refusals.append(.init(.init(code: "remeasurement-engines", detail: subject.identity)))
            }
            let evidenceByEngine = Swift.Dictionary(grouping: selectedEvidence, by: \.rule.engine)
            for measurement in remeasured {
                guard measurement.subject == subject else {
                    refusals.append(.init(.init(code: "stale-subject", detail: measurement.subject.identity)))
                    continue
                }
                guard
                    !measurement.repairs.contains(where: {
                        selectedEvidence.contains($0.id) && Self.actionable($0)
                    })
                else {
                    refusals.append(.init(.init(code: "non-idempotent", detail: measurement.engine.token)))
                    continue
                }
                if measurement.suppressions.contains(where: { selectedEvidence.contains(Self.id($0)) }) {
                    refusals.append(.init(.init(code: "suppression", detail: measurement.engine.token)))
                    continue
                }
                let required = evidenceByEngine[measurement.engine] ?? []
                if !required.isEmpty {
                    let complete = required.allSatisfy { id in
                        measurement.files.contains(id.file)
                            && measurement.rules.active.contains(id.rule)
                            && measurement.rules.applicable.contains(id.rule)
                            && measurement.observations.contains { observation in
                                observation.file == id.file && observation.rule == id.rule
                                    && observation.applicable && observation.coverage == .measured
                            }
                    }
                    if !complete {
                        refusals.append(
                            .init(.init(code: "incomplete-remeasurement", detail: measurement.engine.token))
                        )
                        continue
                    }
                }
                switch measurement.verdict {
                case .clean: break

                case .findings(let findings):
                    if findings.contains(where: {
                        selectedEvidence.contains(Self.id($0)) && $0.repair == .automatic
                    }) {
                        refusals.append(
                            .init(.init(code: "postmeasurement-findings", detail: measurement.engine.token))
                        )
                    }

                case .unmeasured(let reasons): refusals.append(contentsOf: reasons.map(Rule.Source.Repair.Refusal.init))

                case .notRequested:
                    refusals.append(.init(.init(code: "not-requested", detail: measurement.engine.token)))
                }
            }
            let postconditions = files.map { file -> Rule.Source.Repair.Postcondition in
                if let contents = file.contents {
                    return .file(path: file.path.description, digest: Self.digest(contents))
                }
                return .absent(path: file.path.description)
            }
            return Rule.Source.Repair.Plan(
                subject: binding,
                profile: profile,
                sources: sources,
                operations: operations,
                refusals: refusals,
                postconditions: postconditions
            )
        }

        private static func stage(
            _ edit: Rule::Rule.Source.Repair.Evidence.Edit,
            root: Swift.String,
            files: inout [Git.Path: Rule.Source.Repair.Staged.File],
            affected: inout Swift.Set<Git.Path>
        ) throws(Rule::Rule.Source.Reason) -> Rule.Source.Repair.Operation {
            switch edit {
            case .rewrite(let path, let contents):
                let path = try relative(path, root: root)
                try reserve(path, affected: &affected)
                guard let original = files[path]?.contents else {
                    throw .init(code: "malformed-rewrite", detail: path.description)
                }
                let replacement = [UInt8](contents.utf8)
                files[path] = .init(path: path, contents: replacement)
                return .rewrite(path: path.description, expected: digest(original), replacement: replacement)

            case .create(let path, let contents):
                let path = try relative(path, root: root)
                try reserve(path, affected: &affected)
                guard files[path] == nil else { throw .init(code: "create-collision", detail: path.description) }
                let bytes = [UInt8](contents.utf8)
                files[path] = .init(path: path, contents: bytes)
                return .create(path: path.description, contents: bytes)

            case .move(let from, let to):
                let from = try relative(from, root: root)
                let to = try relative(to, root: root)
                try reserve(from, affected: &affected)
                try reserve(to, affected: &affected)
                guard let contents = files[from]?.contents else {
                    throw .init(code: "move-source", detail: from.description)
                }
                guard files[to] == nil else { throw .init(code: "move-collision", detail: to.description) }
                files[from] = .init(path: from, contents: nil)
                files[to] = .init(path: to, contents: contents)
                return .move(from: from.description, to: to.description, expected: digest(contents))

            case .delete(let path):
                let path = try relative(path, root: root)
                try reserve(path, affected: &affected)
                guard let contents = files[path]?.contents else {
                    throw .init(code: "delete-source", detail: path.description)
                }
                files[path] = .init(path: path, contents: nil)
                return .delete(path: path.description, expected: digest(contents))
            }
        }

        private static func reserve(
            _ path: Git.Path,
            affected: inout Swift.Set<Git.Path>
        ) throws(Rule::Rule.Source.Reason) {
            guard affected.insert(path).inserted else {
                throw .init(code: "overlapping-engine-conflict", detail: path.description)
            }
        }

        private static func relative(
            _ path: Swift.String,
            root: Swift.String
        ) throws(Rule::Rule.Source.Reason) -> Git.Path {
            let relative: Swift.String
            let prefix = root.hasSuffix("/") ? root : root + "/"
            if path.hasPrefix(prefix) {
                relative = Swift.String(path.dropFirst(prefix.count))
            } else if path.hasPrefix("/") {
                throw .init(code: "path-escape", detail: path)
            } else {
                relative = path
            }
            guard let tracked = Git.Path(rawValue: relative) else { throw .init(code: "path-escape", detail: path) }
            return tracked
        }

        private static func digest(_ contents: [UInt8]) -> Swift.String {
            NIST.FIPS.`180-4`.SHA256.digest(contents.map(Byte.init(_:))).hex
        }

        private static func rank(_ engine: Rule::Rule.Source.Engine.ID) -> Swift.Int {
            switch engine.token {
            case "swift-linter": 0
            case "swiftlint": 1
            case "swift-format": 2
            default: 3
            }
        }

        private static func id(_ finding: Rule::Rule.Source.Finding) -> Rule::Rule.Source.Repair.Evidence.ID {
            .init(
                file: finding.diagnostic.location.file.path?.string ?? finding.diagnostic.location.file.id,
                rule: finding.rule
            )
        }

        private static func actionable(_ evidence: Rule::Rule.Source.Repair.Evidence) -> Swift.Bool {
            switch evidence.disposition {
            case .edits, .refused: true
            case .unchanged: false
            }
        }

        private static func ordered(
            _ lhs: Rule::Rule.Source.Repair.Evidence.ID,
            _ rhs: Rule::Rule.Source.Repair.Evidence.ID
        ) -> Swift.Bool {
            (lhs.rule.engine.token, lhs.rule.token, lhs.file)
                < (rhs.rule.engine.token, rhs.rule.token, rhs.file)
        }
    }
#endif
