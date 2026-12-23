#if Command
    import Git
    import Path

    extension Rule.Source.Engine.Driver {
        package static func format(process: Rule::Rule.Source.Engine.Process) -> Self {
            let id = Rule::Rule.Source.Engine.ID("swift-format")
            return Self(
                id: id,
                measure: { subject, profile in
                    let files = sourceSwiftFormatFiles(subject)
                    let result = await process.run(
                        profile.executable,
                        ["lint", "--strict", "--configuration", profile.configuration.path.description] + files,
                        subject.root,
                        profile.environment
                    )
                    return Rule::Rule.Source.Measurement.format(
                        engine: id,
                        subject: subject,
                        rules: profile.rules,
                        status: result.status,
                        output: result.output,
                        diagnostics: result.diagnostics
                    )
                },
                repair: { subject, profile in
                    let files = sourceSwiftFormatFiles(subject)
                    let lint = await process.run(
                        profile.executable,
                        ["lint", "--strict", "--configuration", profile.configuration.path.description] + files,
                        subject.root,
                        profile.environment
                    )
                    let measurement = Rule::Rule.Source.Measurement.format(
                        engine: id,
                        subject: subject,
                        rules: profile.rules,
                        status: lint.status,
                        output: lint.output,
                        diagnostics: lint.diagnostics
                    )
                    guard case .findings(let findings) = measurement.verdict else {
                        return .init(edits: [])
                    }
                    var edits: [Rule::Rule.Source.Repair.Proposal.Edit] = []
                    var refusals: [Rule::Rule.Source.Reason] = []
                    let artifacts = Swift.Dictionary(subject.artifacts.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
                    for file in Set(findings.compactMap(\.diagnostic.location.file.path?.string)).sorted() {
                        let repair = await process.run(
                            profile.executable,
                            ["format", "--configuration", profile.configuration.path.description, file],
                            subject.root,
                            profile.environment
                        )
                        guard repair.status == 0, repair.diagnostics.isEmpty else {
                            refusals.append(
                                .init(
                                    code: "repair-engine-status",
                                    detail: "status \(repair.status)" + (repair.diagnostics.isEmpty ? "" : "; stderr: \(repair.diagnostics)")
                                )
                            )
                            continue
                        }
                        let prefix = subject.root.hasSuffix("/") ? subject.root : subject.root + "/"
                        guard file.hasPrefix(prefix),
                            let artifact = Git.Path(rawValue: Swift.String(file.dropFirst(prefix.count))).flatMap({ artifacts[$0] })
                        else {
                            refusals.append(.init(code: "repair-file-mismatch", detail: file))
                            continue
                        }
                        edits.append(
                            .init(
                                path: file,
                                expected: artifact.digest.hex,
                                replacement: Array(repair.output.utf8)
                            )
                        )
                    }
                    return .init(edits: edits, refusals: refusals)
                }
            )
        }
    }

    internal func sourceSwiftFormatFiles(_ subject: Rule::Rule.Source.Subject) -> [Swift.String] {
        subject.paths(of: .swift).map { file in
            if subject.root.hasSuffix("/") { return subject.root + file.description }
            return subject.root + "/" + file.description
        }.sorted()
    }
#endif
