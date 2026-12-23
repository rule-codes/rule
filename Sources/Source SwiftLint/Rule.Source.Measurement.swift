#if Command
    internal import JSON
    internal import Path

    extension Rule.Source.Measurement {
        package static func lint(
            engine: Rule::Rule.Source.Engine.ID,
            subject: Rule::Rule.Source.Subject,
            rules: [Rule::Rule.Source.Check.ID],
            status: Swift.Int32,
            output: Swift.String,
            diagnostics: Swift.String
        ) -> Self {
            let files = sourceSwiftLintFiles(subject)
            guard !files.isEmpty else {
                return sourceSwiftLintUnmeasured(
                    engine: engine,
                    subject: subject,
                    rules: rules,
                    files: files,
                    code: "zero-files",
                    detail: "no source files"
                )
            }
            guard !rules.isEmpty else {
                return sourceSwiftLintUnmeasured(
                    engine: engine,
                    subject: subject,
                    rules: rules,
                    files: files,
                    code: "zero-rules",
                    detail: "no active rules"
                )
            }
            let canonicalRules = rules.sorted { $0.token < $1.token }
            guard canonicalRules == rules,
                Swift.Set(rules).count == rules.count,
                rules.allSatisfy({ $0.engine == engine && !$0.token.isEmpty })
            else {
                return sourceSwiftLintUnmeasured(
                    engine: engine,
                    subject: subject,
                    rules: rules,
                    files: files,
                    code: "rule-profile",
                    detail: "swiftlint rules must be unique, canonical, and owned by the engine"
                )
            }
            guard diagnostics.isEmpty else {
                return sourceSwiftLintUnmeasured(
                    engine: engine,
                    subject: subject,
                    rules: rules,
                    files: files,
                    code: "unexpected-diagnostics",
                    detail: diagnostics
                )
            }
            do throws(Rule::Rule.Source.Reason) {
                return try sourceSwiftLintMeasurement(
                    engine: engine,
                    subject: subject,
                    rules: rules,
                    files: files,
                    status: status,
                    output: output
                )
            } catch {
                return sourceSwiftLintUnmeasured(
                    engine: engine,
                    subject: subject,
                    rules: rules,
                    files: files,
                    code: error.code,
                    detail: error.detail
                )
            }
        }
    }

    private func sourceSwiftLintMeasurement(
        engine: Rule::Rule.Source.Engine.ID,
        subject: Rule::Rule.Source.Subject,
        rules: [Rule::Rule.Source.Check.ID],
        files: [Swift.String],
        status: Swift.Int32,
        output: Swift.String
    ) throws(Rule::Rule.Source.Reason) -> Rule::Rule.Source.Measurement {
        let document: JSON
        do throws(JSON.Error) {
            document = try JSON.parse(output)
        } catch {
            throw .init(code: "malformed-output", detail: Swift.String(describing: error))
        }
        guard let records = document.array else {
            throw .init(code: "malformed-output", detail: "swiftlint output must be an array")
        }

        let ruleTokens = Swift.Set(rules.map(\.token))
        var findings: [Rule::Rule.Source.Finding] = []
        findings.reserveCapacity(records.count)
        for record in records {
            guard let object = record.dictionary else {
                throw .init(code: "malformed-output", detail: "finding must be an object")
            }
            let expected: Swift.Set<Swift.String> = [
                "character", "file", "line", "reason", "rule_id", "severity", "type",
            ]
            guard Swift.Set(object.keys) == expected else {
                throw .init(code: "unconsumed-output", detail: "swiftlint finding keys differ")
            }
            guard let fileJSON = object["file"],
                let lineJSON = object["line"],
                let characterJSON = object["character"],
                let reasonJSON = object["reason"],
                let ruleJSON = object["rule_id"],
                let severityJSON = object["severity"],
                let typeJSON = object["type"]
            else {
                throw .init(code: "unconsumed-output", detail: "swiftlint finding is incomplete")
            }
            let file = try sourceSwiftLintString(fileJSON, field: "file")
            guard files.contains(file) else {
                throw .init(code: "file-mismatch", detail: file)
            }
            let path: Path
            do throws(Path.Error) {
                path = try Path(validating: file)
            } catch {
                throw .init(code: "finding-location", detail: "\(file): \(error)")
            }
            let token = try sourceSwiftLintString(ruleJSON, field: "rule_id")
            guard ruleTokens.contains(token) else {
                throw .init(code: "rule-mismatch", detail: token)
            }
            let line = try sourceSwiftLintInt(lineJSON, field: "line")
            guard line > 0 else {
                throw .init(code: "finding-location", detail: "line must be positive")
            }
            let column: Swift.Int
            if characterJSON.isNull {
                column = 1
            } else {
                column = try sourceSwiftLintInt(characterJSON, field: "character")
                guard column > 0 else {
                    throw .init(code: "finding-location", detail: "character must be positive or null")
                }
            }
            let severity: Diagnostic.Severity
            switch try sourceSwiftLintString(severityJSON, field: "severity") {
            case "Error": severity = .error
            case "Warning": severity = .warning
            default: throw .init(code: "finding-severity", detail: "unknown swiftlint severity")
            }
            let message = try sourceSwiftLintString(reasonJSON, field: "reason")
            let type = try sourceSwiftLintString(typeJSON, field: "type")
            guard !message.isEmpty, !type.isEmpty else {
                throw .init(code: "finding-content", detail: "reason and type must be nonempty")
            }
            findings.append(
                .init(
                    rule: .init(engine: engine, token: token),
                    diagnostic: .init(
                        location: .init(fileID: file, filePath: path, line: Text.Line.Number(UInt(line)), column: Text.Line.Column(_unchecked: Cardinal(UInt(column)))),
                        severity: severity,
                        identifier: token,
                        message: message
                    ),
                    repair: .unavailable(
                        .init(code: "repair-evidence-unavailable", detail: file)
                    )
                )
            )
        }
        guard Swift.Set(findings).count == findings.count else {
            throw .init(code: "duplicate-finding", detail: "swiftlint repeated a finding")
        }
        findings.sort {
            let left = $0.diagnostic.location
            let right = $1.diagnostic.location
            return (left.file.path?.string ?? left.file.id, left.line, left.column, $0.rule.token)
                < (right.file.path?.string ?? right.file.id, right.line, right.column, $1.rule.token)
        }

        let expectedStatus: Swift.Int32 = findings.contains { $0.diagnostic.severity == .error } ? 2 : 0
        guard status == expectedStatus else {
            throw .init(
                code: "engine-status-mismatch",
                detail: "expected status \(expectedStatus), received \(status)"
            )
        }
        let observations = files.flatMap { file in
            rules.map { rule in
                Rule::Rule.Source.Check.Observation(
                    file: file,
                    rule: rule,
                    applicable: true,
                    coverage: .measured
                )
            }
        }
        return .init(
            engine: engine,
            subject: subject,
            rules: .init(active: rules, applicable: rules),
            files: files,
            observations: observations,
            repairs: Rule::Rule.Source.Repair.Evidence.refusals(for: findings),
            verdict: findings.isEmpty ? .clean : .findings(findings)
        )
    }

    private func sourceSwiftLintString(
        _ json: JSON,
        field: Swift.String
    ) throws(Rule::Rule.Source.Reason) -> Swift.String {
        do throws(JSON.Error) {
            return try Swift.String(json: json)
        } catch {
            throw .init(code: "malformed-output", detail: "\(field) is not a string")
        }
    }

    private func sourceSwiftLintInt(
        _ json: JSON,
        field: Swift.String
    ) throws(Rule::Rule.Source.Reason) -> Swift.Int {
        do throws(JSON.Error) {
            return try Swift.Int(json: json)
        } catch {
            throw .init(code: "malformed-output", detail: "\(field) is not an integer")
        }
    }

    private func sourceSwiftLintUnmeasured(
        engine: Rule::Rule.Source.Engine.ID,
        subject: Rule::Rule.Source.Subject,
        rules: [Rule::Rule.Source.Check.ID],
        files: [Swift.String],
        code: Swift.String,
        detail: Swift.String
    ) -> Rule::Rule.Source.Measurement {
        .init(
            engine: engine,
            subject: subject,
            rules: .init(active: rules, applicable: []),
            files: files,
            verdict: .unmeasured([.init(code: code, detail: detail)])
        )
    }
#endif
