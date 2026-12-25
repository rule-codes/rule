#if Command
    import Git

    extension Rule.Source.Repair {
        package struct Transaction: Sendable {
            package init() {}
        }
    }

    extension Rule.Source.Repair.Transaction {

        package func apply(_ members: [Member]) -> Result<Void, Rule::Rule.Source.Reason> {
            guard !members.isEmpty else {
                return .failure(.init(code: "empty-transaction", detail: "no repair subjects"))
            }
            var identities: Swift.Set<Swift.String> = []
            for member in members {
                guard identities.insert(member.subject.identity).inserted else {
                    return .failure(.init(code: "duplicate-subject", detail: member.subject.identity))
                }
                if let reason = validate(member) { return .failure(reason) }
            }

            var journal: [(files: Rule.Source.Repair.Disk, operation: Rule.Source.Repair.Operation)] = []
            for member in members {
                for operation in member.plan.operations {
                    switch publish(operation, files: member.files, journal: &journal) {
                    case .success: break

                    case .failure(let reason):
                        return rollback(journal, after: reason)
                    }
                }
            }
            for member in members {
                for postcondition in member.plan.postconditions {
                    switch postcondition {
                    case .file(let path, let expected):
                        switch member.files.read(path) {
                        case .success(let contents):
                            guard digest(contents) == expected else {
                                return rollback(
                                    journal,
                                    after: .init(
                                        code: "postcondition",
                                        detail: "digest mismatch at \(member.subject.identity):\(path)"
                                    )
                                )
                            }

                        case .failure(let reason): return rollback(journal, after: reason)
                        }

                    case .absent(let path):
                        guard !member.files.exists(path) else {
                            return rollback(
                                journal,
                                after: .init(
                                    code: "postcondition",
                                    detail: "file exists at \(member.subject.identity):\(path)"
                                )
                            )
                        }
                    }
                }
            }
            return .success(())
        }

        private func validate(_ member: Member) -> Rule::Rule.Source.Reason? {
            let plan = member.plan
            guard plan.subject == member.subject else {
                return .init(code: "stale-subject", detail: member.subject.identity)
            }
            guard plan.profile == member.profile else {
                return .init(code: "stale-profile", detail: member.profile.hex)
            }
            guard plan.sources == member.sources else {
                return .init(code: "stale-sources", detail: member.sources.hex)
            }
            guard plan.refusals.isEmpty else {
                return .init(code: "repair-refusal", detail: plan.refusals[0].reason.detail)
            }
            return validate(plan.operations)
        }

        private func publish(
            _ operation: Rule.Source.Repair.Operation,
            files: Rule.Source.Repair.Disk,
            journal: inout [(files: Rule.Source.Repair.Disk, operation: Rule.Source.Repair.Operation)]
        ) -> Result<Void, Rule::Rule.Source.Reason> {
            let expected = operation.expected
            func escape(_ text: Swift.String) -> Result<Void, Rule::Rule.Source.Reason> {
                .failure(.init(code: "path-escape", detail: text))
            }
            switch operation.edit {
            case .rewrite(let path, let replacement):
                guard let tracked = Git.Path(rawValue: path) else { return escape(path) }
                switch files.read(path) {
                case .failure(let reason): return .failure(reason)

                case .success(let original):
                    guard digest(original) == expected else {
                        return .failure(.init(code: "stale-file", detail: path))
                    }
                    switch files.write(path, replacement) {
                    case .failure(let reason): return .failure(reason)

                    case .success:
                        journal.append(
                            (
                                files,
                                .rewrite(
                                    path: tracked,
                                    expected: digest(replacement),
                                    replacement: original
                                )
                            )
                        )
                        return .success(())
                    }
                }

            case .create(let path, let contents):
                guard let tracked = Git.Path(rawValue: path) else { return escape(path) }
                guard !files.exists(path) else {
                    return .failure(.init(code: "create-collision", detail: path))
                }
                switch files.write(path, contents) {
                case .failure(let reason): return .failure(reason)

                case .success:
                    journal.append((files, .delete(path: tracked, expected: digest(contents))))
                    return .success(())
                }

            case .move(let from, let to):
                guard !files.exists(to) else {
                    return .failure(.init(code: "move-collision", detail: to))
                }
                switch files.read(from) {
                case .failure(let reason): return .failure(reason)

                case .success(let contents):
                    guard digest(contents) == expected else {
                        return .failure(.init(code: "stale-file", detail: from))
                    }
                    switch files.move(from, to) {
                    case .failure(let reason): return .failure(reason)

                    case .success:
                        journal.append((files, .move(from: to, to: from, expected: digest(contents))))
                        return .success(())
                    }
                }

            case .delete(let path):
                guard let tracked = Git.Path(rawValue: path) else { return escape(path) }
                switch files.read(path) {
                case .failure(let reason): return .failure(reason)

                case .success(let contents):
                    guard digest(contents) == expected else {
                        return .failure(.init(code: "stale-file", detail: path))
                    }
                    switch files.delete(path) {
                    case .failure(let reason): return .failure(reason)

                    case .success:
                        journal.append((files, .create(path: tracked, contents: contents)))
                        return .success(())
                    }
                }
            }
        }

        private func rollback(
            _ journal: [(files: Rule.Source.Repair.Disk, operation: Rule.Source.Repair.Operation)],
            after reason: Rule::Rule.Source.Reason
        ) -> Result<Void, Rule::Rule.Source.Reason> {
            var ignored: [(files: Rule.Source.Repair.Disk, operation: Rule.Source.Repair.Operation)] = []
            for entry in journal.reversed() {
                if case .failure(let rollback) = publish(
                    entry.operation,
                    files: entry.files,
                    journal: &ignored
                ) {
                    return .failure(
                        .init(
                            code: "rollback",
                            detail: "\(reason.detail); rollback: \(rollback.detail)"
                        )
                    )
                }
            }
            return .failure(reason)
        }

        private func validate(_ operations: [Rule.Source.Repair.Operation]) -> Rule::Rule.Source.Reason? {
            var paths: Set<Swift.String> = []
            for operation in operations {
                for path in operation.edit.paths {
                    guard !path.hasPrefix("/"),
                        !path.split(separator: "/").contains("..")
                    else {
                        return .init(code: "path-escape", detail: path)
                    }
                    guard paths.insert(path).inserted else {
                        return .init(code: "path-collision", detail: path)
                    }
                }
            }
            return nil
        }

        private func digest(_ contents: [UInt8]) -> Swift.String {
            NIST.FIPS.`180-4`.SHA256.digest(contents.map(Byte.init(_:))).hex
        }
    }
#endif
