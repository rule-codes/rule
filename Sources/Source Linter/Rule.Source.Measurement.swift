internal import JSON

extension Rule.Source.Measurement {
    public static func linter(
        engine: Rule_Model::Rule.Source.Engine.ID,
        subject: Rule_Model::Rule.Source.Subject,
        rules: [Rule_Model::Rule.Source.Rule.ID],
        generated: Swift.Set<Swift.String> = [],
        status: Swift.Int32,
        output: Swift.String,
        diagnostics: Swift.String
    ) -> Self {
        let linted = subject.linted(generated: generated)
        guard !linted.isEmpty else {
            return sourceLinterUnmeasured(
                engine: engine,
                subject: subject,
                rules: rules,
                files: linted,
                code: "zero-files",
                detail: "no source files"
            )
        }
        guard !rules.isEmpty else {
            return sourceLinterUnmeasured(
                engine: engine,
                subject: subject,
                rules: rules,
                files: linted,
                code: "zero-rules",
                detail: "no active rules"
            )
        }
        do throws(Rule_Model::Rule.Source.Reason) {
            return try sourceLinterMeasurement(
                engine: engine,
                subject: subject,
                rules: rules,
                linted: linted,
                status: status,
                output: output
            )
        } catch {
            return sourceLinterUnmeasured(
                engine: engine,
                subject: subject,
                rules: rules,
                files: linted,
                code: error.code,
                detail: error.detail + (diagnostics.isEmpty ? "" : "; stderr: \(diagnostics)")
            )
        }
    }
}

private func sourceLinterMeasurement(
    engine: Rule_Model::Rule.Source.Engine.ID,
    subject: Rule_Model::Rule.Source.Subject,
    rules: [Rule_Model::Rule.Source.Rule.ID],
    linted: [Swift.String],
    status: Swift.Int32,
    output: Swift.String
) throws(Rule_Model::Rule.Source.Reason) -> Rule_Model::Rule.Source.Measurement {
    let document: JSON
    do throws(JSON.Error) {
        document = try JSON.parse(output)
    } catch {
        throw .init(code: "malformed-output", detail: Swift.String(describing: error))
    }
    let root = try sourceLinterObject(
        document,
        required: [
            "schema", "files", "activeRules", "applicableRules", "observations",
            "findings", "suppressions", "repairProposals", "controls", "summary",
        ]
    )
    guard try sourceLinterInt(root["schema"]) == 2 else {
        throw .init(code: "schema-mismatch", detail: "expected swift-linter schema 2")
    }

    let expectedRuleTokens = rules.map(\.token)
    let activeTokens = try sourceLinterStrings(root["activeRules"])
    guard activeTokens == expectedRuleTokens else {
        throw .init(
            code: "active-rule-mismatch",
            detail: "expected \(expectedRuleTokens), received \(activeTokens)"
        )
    }

    let expectedFiles = linted.map { file in
        if file.hasPrefix("/") { return file }
        if subject.root.hasSuffix("/") { return subject.root + file }
        return subject.root + "/" + file
    }.sorted()
    let files = try sourceLinterStrings(root["files"])
    guard files.sorted() == expectedFiles else {
        throw .init(code: "file-mismatch", detail: "linter file set differs from subject")
    }

    let observationsJSON = try sourceLinterArray(root["observations"])
    var observations: [Rule_Model::Rule.Source.Rule.Observation] = []
    var observationKeys: Swift.Set<Swift.String> = []
    var unmeasured: [Rule_Model::Rule.Source.Reason] = []
    for value in observationsJSON {
        let object = try sourceLinterObject(
            value,
            required: ["file", "rule", "applicable", "coverage"]
        )
        let file = try sourceLinterString(object["file"])
        let token = try sourceLinterString(object["rule"])
        guard expectedFiles.contains(file), expectedRuleTokens.contains(token) else {
            throw .init(code: "observation-identity", detail: "unknown file or rule")
        }
        let key = file + "\u{0}" + token
        guard observationKeys.insert(key).inserted else {
            throw .init(code: "duplicate-observation", detail: key)
        }
        let coverageObject = try sourceLinterObject(
            object["coverage"],
            required: ["status"],
            optional: ["reason"]
        )
        let coverage: Rule_Model::Rule.Source.Rule.Coverage
        switch try sourceLinterString(coverageObject["status"]) {
        case "measured":
            guard coverageObject["reason"] == nil else {
                throw .init(code: "coverage-shape", detail: "measured coverage carried a reason")
            }
            coverage = .measured

        case "unmeasured":
            guard let reasonJSON = coverageObject["reason"] else {
                throw .init(code: "coverage-shape", detail: "unmeasured coverage omitted reason")
            }
            let reason = try sourceLinterReason(reasonJSON)
            coverage = .unmeasured(reason)
            unmeasured.append(reason)

        default:
            throw .init(code: "coverage-shape", detail: "unknown coverage status")
        }
        observations.append(
            .init(
                file: file,
                rule: .init(engine: engine, token: token),
                applicable: try sourceLinterBool(object["applicable"]),
                coverage: coverage
            )
        )
    }
    guard observationKeys.count == expectedFiles.count * expectedRuleTokens.count else {
        throw .init(code: "observation-count", detail: "file/rule matrix is incomplete")
    }

    let applicableTokens = try sourceLinterStrings(root["applicableRules"])
    let derivedApplicable = expectedRuleTokens.filter { token in
        observations.contains { $0.rule.token == token && $0.applicable }
    }
    guard applicableTokens == derivedApplicable else {
        throw .init(code: "applicable-rule-mismatch", detail: "applicable rule set disagrees")
    }

    let repairs = try sourceLinterRepairs(
        root["repairProposals"],
        engine: engine,
        files: expectedFiles,
        rules: expectedRuleTokens
    )
    let repairKeys = repairs.map { $0.file + "\u{0}" + $0.rule.token }
    guard Swift.Set(repairKeys).count == repairKeys.count else {
        throw .init(code: "duplicate-repair", detail: "duplicate file/rule repair proposal")
    }
    let repairByKey = Swift.Dictionary(uniqueKeysWithValues: Swift.zip(repairKeys, repairs))

    let findings = try sourceLinterFindings(
        root["findings"],
        engine: engine,
        files: expectedFiles,
        rules: expectedRuleTokens,
        repairs: repairByKey
    )
    let suppressions = try sourceLinterFindings(
        root["suppressions"],
        engine: engine,
        files: expectedFiles,
        rules: expectedRuleTokens,
        repairs: repairByKey
    )
    let findingKeys = Swift.Set(
        (findings + suppressions).map {
            ($0.diagnostic.location.file.path ?? $0.diagnostic.location.file.id)
                + "\u{0}" + $0.rule.token
        }
    )
    guard findingKeys == Swift.Set(repairByKey.keys) else {
        throw .init(code: "repair-coverage", detail: "repair proposals do not match findings")
    }

    let controls = try sourceLinterControls(
        root["controls"],
        engine: engine,
        rules: expectedRuleTokens
    )
    let unmeasuredControls = controls.compactMap { evidence -> Rule_Model::Rule.Source.Reason? in
        if case .unmeasured(let reasons) = evidence.verdict { return reasons.first }
        return nil
    }
    let failedControls = controls.count { evidence in
        if case .findings = evidence.verdict { true } else { false }
    }

    let summary = try sourceLinterObject(
        root["summary"],
        required: [
            "files", "activeRules", "applicableRules", "applicableObservations",
            "measuredObservations", "unmeasuredObservations", "findings",
            "suppressions", "repairProposals",
            "controls", "failedControls", "unmeasuredControls",
        ]
    )
    let measuredCount = observations.count { if case .measured = $0.coverage { true } else { false } }
    let expectedCounts: [Swift.String: Swift.Int] = [
        "files": files.count,
        "activeRules": activeTokens.count,
        "applicableRules": applicableTokens.count,
        "applicableObservations": observations.count { $0.applicable },
        "measuredObservations": measuredCount,
        "unmeasuredObservations": unmeasured.count,
        "findings": findings.count,
        "suppressions": suppressions.count,
        "repairProposals": repairs.count,
        "controls": controls.count,
        "failedControls": failedControls,
        "unmeasuredControls": unmeasuredControls.count,
    ]
    for (key, count) in expectedCounts {
        guard try sourceLinterInt(summary[key]) == count else {
            throw .init(code: "summary-mismatch", detail: "summary field '\(key)' disagrees")
        }
    }

    let hasError = findings.contains { $0.diagnostic.severity == .error }
    let expectedStatus: Swift.Int32 =
        unmeasured.isEmpty && unmeasuredControls.isEmpty
        ? (hasError || failedControls > 0 ? 1 : 0)
        : 2
    guard status == expectedStatus else {
        throw .init(
            code: "engine-status-mismatch",
            detail: "expected status \(expectedStatus), received \(status)"
        )
    }

    let verdict: Rule_Model::Rule.Source.Measurement.Verdict =
        if !unmeasured.isEmpty {
            .unmeasured(unmeasured)
        } else if findings.isEmpty {
            .clean
        } else {
            .findings(findings)
        }
    return Rule_Model::Rule.Source.Measurement(
        engine: engine,
        subject: subject,
        activeRules: rules,
        applicableRules: applicableTokens.map { .init(engine: engine, token: $0) },
        files: files,
        observations: observations,
        suppressions: suppressions,
        repairs: repairs,
        controls: controls,
        verdict: verdict
    )
}

private func sourceLinterControls(
    _ value: JSON?,
    engine: Rule_Model::Rule.Source.Engine.ID,
    rules: [Swift.String]
) throws(Rule_Model::Rule.Source.Reason) -> [Rule_Model::Rule.Source.Rule.Control.Evidence] {
    let values = try sourceLinterArray(value)
    var identities: Swift.Set<Swift.String> = []
    var evidence: [Rule_Model::Rule.Source.Rule.Control.Evidence] = []
    for value in values {
        let object = try sourceLinterObject(
            value,
            required: ["identity", "rule", "expectation", "actualFindings", "coverage"]
        )
        let identity = try sourceLinterString(object["identity"])
        let token = try sourceLinterString(object["rule"])
        guard !identity.isEmpty, identities.insert(identity).inserted, rules.contains(token) else {
            throw .init(code: "control-identity", detail: "duplicate, empty, or unknown control")
        }
        let expectationObject = try sourceLinterObject(
            object["expectation"],
            required: ["status"],
            optional: ["count"]
        )
        let expectation: Rule_Model::Rule.Source.Artifact.Purpose.Control.Expectation
        let expectedFindings: Swift.Int
        switch try sourceLinterString(expectationObject["status"]) {
        case "clean":
            guard expectationObject["count"] == nil else {
                throw .init(code: "control-expectation", detail: "clean control carried a count")
            }
            expectation = .clean
            expectedFindings = 0

        case "findings":
            let count = try sourceLinterInt(expectationObject["count"])
            guard count > 0 else {
                throw .init(code: "control-expectation", detail: "finding count must be positive")
            }
            expectation = .findings(count)
            expectedFindings = count

        default:
            throw .init(code: "control-expectation", detail: "unknown status")
        }
        let actual = try sourceLinterInt(object["actualFindings"])
        guard actual >= 0 else { throw .init(code: "control-count", detail: "negative count") }
        let coverageObject = try sourceLinterObject(
            object["coverage"],
            required: ["status"],
            optional: ["reason"]
        )
        let verdict: Rule_Model::Rule.Source.Artifact.Verdict
        switch try sourceLinterString(coverageObject["status"]) {
        case "measured":
            guard coverageObject["reason"] == nil else {
                throw .init(code: "control-coverage", detail: "measured control carried a reason")
            }
            verdict =
                actual == expectedFindings
                ? .clean
                : .findings([
                    .init(code: "control-count", detail: "expected \(expectedFindings), received \(actual)")
                ])

        case "unmeasured":
            guard let reason = coverageObject["reason"] else {
                throw .init(code: "control-coverage", detail: "unmeasured control omitted reason")
            }
            verdict = .unmeasured([try sourceLinterReason(reason)])

        default:
            throw .init(code: "control-coverage", detail: "unknown status")
        }
        evidence.append(
            .init(
                identity: identity,
                rule: .init(engine: engine, token: token),
                expectation: expectation,
                actualFindings: actual,
                verdict: verdict
            )
        )
    }
    let coveredRules = Swift.Set(evidence.map(\.rule.token))
    guard coveredRules == Swift.Set(rules) else {
        throw .init(code: "control-catalog", detail: "every active rule requires control evidence")
    }
    return evidence
}

private func sourceLinterRepairs(
    _ value: JSON?,
    engine: Rule_Model::Rule.Source.Engine.ID,
    files: [Swift.String],
    rules: [Swift.String]
) throws(Rule_Model::Rule.Source.Reason) -> [Rule_Model::Rule.Source.Repair.Evidence] {
    let values = try sourceLinterArray(value)
    var evidence: [Rule_Model::Rule.Source.Repair.Evidence] = []
    evidence.reserveCapacity(values.count)
    for value in values {
        let object = try sourceLinterObject(
            value,
            required: ["file", "rule", "proposal"]
        )
        let proposal = try sourceLinterObject(
            object["proposal"],
            required: ["status"],
            optional: ["edits", "reason"]
        )
        let file = try sourceLinterString(object["file"])
        let token = try sourceLinterString(object["rule"])
        guard files.contains(file), rules.contains(token) else {
            throw .init(code: "repair-identity", detail: "unknown file or rule")
        }
        let disposition: Rule_Model::Rule.Source.Repair.Evidence.Disposition
        switch try sourceLinterString(proposal["status"]) {
        case "unchanged":
            guard proposal["edits"] == nil, proposal["reason"] == nil else {
                throw .init(code: "repair-shape", detail: "unchanged carried extra evidence")
            }
            disposition = .unchanged

        case "refused":
            guard let reason = proposal["reason"], proposal["edits"] == nil else {
                throw .init(code: "repair-shape", detail: "refusal omitted reason")
            }
            disposition = .refused(try sourceLinterReason(reason))

        case "edits":
            guard let edits = proposal["edits"], proposal["reason"] == nil else {
                throw .init(code: "repair-shape", detail: "edits disposition omitted edits")
            }
            let parsed = try sourceLinterArray(edits).map(sourceLinterEdit)
            guard !parsed.isEmpty else {
                throw .init(code: "repair-shape", detail: "edits disposition was empty")
            }
            disposition = .edits(parsed)

        default: throw .init(code: "repair-shape", detail: "unknown disposition")
        }
        evidence.append(
            .init(
                file: file,
                rule: .init(engine: engine, token: token),
                disposition: disposition
            )
        )
    }
    return evidence
}

private func sourceLinterEdit(_ value: JSON) throws(Rule_Model::Rule.Source.Reason) -> Rule_Model::Rule.Source.Repair.Evidence.Edit {
    let operationObject = try sourceLinterObject(
        value,
        required: ["operation"],
        optional: ["path", "contents", "from", "to"]
    )
    let operation = try sourceLinterString(operationObject["operation"])
    let object: [Swift.String: JSON]
    switch operation {
    case "rewrite", "create":
        object = try sourceLinterObject(value, required: ["operation", "path", "contents"])

    case "move":
        object = try sourceLinterObject(value, required: ["operation", "from", "to"])

    case "delete":
        object = try sourceLinterObject(value, required: ["operation", "path"])

    default:
        throw .init(code: "repair-edit", detail: "unknown edit operation")
    }
    switch operation {
    case "rewrite":
        return try .rewrite(
            path: sourceLinterString(object["path"]),
            contents: sourceLinterString(object["contents"])
        )

    case "create":
        return try .create(
            path: sourceLinterString(object["path"]),
            contents: sourceLinterString(object["contents"])
        )

    case "move":
        return try .move(
            from: sourceLinterString(object["from"]),
            to: sourceLinterString(object["to"])
        )

    case "delete": return try .delete(path: sourceLinterString(object["path"]))
    default: preconditionFailure("operation was validated")
    }
}

private func sourceLinterFindings(
    _ value: JSON?,
    engine: Rule_Model::Rule.Source.Engine.ID,
    files: [Swift.String],
    rules: [Swift.String],
    repairs: [Swift.String: Rule_Model::Rule.Source.Repair.Evidence]
) throws(Rule_Model::Rule.Source.Reason) -> [Rule_Model::Rule.Source.Finding] {
    let values = try sourceLinterArray(value)
    var findings: [Rule_Model::Rule.Source.Finding] = []
    findings.reserveCapacity(values.count)
    for value in values {
        let object = try sourceLinterObject(
            value,
            required: ["rule", "severity", "message", "fileID", "line", "column"],
            optional: ["filePath", "visibility"]
        )
        let token = try sourceLinterString(object["rule"])
        let fileID = try sourceLinterString(object["fileID"])
        let path = try object["filePath"].map(sourceLinterString) ?? fileID
        guard rules.contains(token), files.contains(path) else {
            throw .init(code: "finding-identity", detail: "unknown file or rule")
        }
        if let visibility = object["visibility"] { _ = try sourceLinterString(visibility) }
        let severity: Diagnostic.Severity
        switch try sourceLinterString(object["severity"]) {
        case "error": severity = .error
        case "warning": severity = .warning
        case "note": severity = .note
        case "remark": severity = .remark
        default: throw .init(code: "finding-severity", detail: "unknown severity")
        }
        let line = try sourceLinterInt(object["line"])
        let column = try sourceLinterInt(object["column"])
        guard line > 0, column > 0 else {
            throw .init(code: "finding-location", detail: "line and column must be positive")
        }
        let key = path + "\u{0}" + token
        guard let repair = repairs[key] else {
            throw .init(code: "repair-coverage", detail: "finding omitted repair proposal")
        }
        findings.append(
            try Rule_Model::Rule.Source.Finding(
                rule: .init(engine: engine, token: token),
                diagnostic: .init(
                    location: .init(fileID: fileID, filePath: path, line: Text.Line.Number(UInt(line)), column: Text.Line.Column(_unchecked: Cardinal(UInt(column)))),
                    severity: severity,
                    identifier: token,
                    message: sourceLinterString(object["message"])
                ),
                repair: sourceLinterCapability(repair.disposition)
            )
        )
    }
    return findings
}

private func sourceLinterCapability(
    _ disposition: Rule_Model::Rule.Source.Repair.Evidence.Disposition
) -> Rule_Model::Rule.Source.Repair.Capability {
    switch disposition {
    case .unchanged:
        .unavailable(.init(code: "unchanged", detail: "rule proposed no edit"))

    case .refused(let reason): .unavailable(reason)

    case .edits(let edits):
        if edits.count == 1, case .rewrite = edits[0] { .automatic } else { .transactional }
    }
}

private func sourceLinterReason(_ value: JSON) throws(Rule_Model::Rule.Source.Reason) -> Rule_Model::Rule.Source.Reason {
    let object = try sourceLinterObject(value, required: ["code"], optional: ["detail"])
    let detail: Swift.String = if let value = object["detail"] { try sourceLinterString(value) } else { "" }
    return .init(code: try sourceLinterString(object["code"]), detail: detail)
}

private func sourceLinterObject(
    _ value: JSON?,
    required: Swift.Set<Swift.String>,
    optional: Swift.Set<Swift.String> = []
) throws(Rule_Model::Rule.Source.Reason) -> [Swift.String: JSON] {
    guard let value, let members = value.object else {
        throw .init(code: "malformed-output", detail: "expected object")
    }
    let keys = members.map(\.key)
    let keySet = Swift.Set(keys)
    guard keySet.count == keys.count,
        required.isSubset(of: keySet),
        keySet.isSubset(of: required.union(optional))
    else {
        throw .init(code: "unconsumed-output", detail: "object keys disagree with schema")
    }
    return Swift.Dictionary(uniqueKeysWithValues: members.map { ($0.key, $0.value) })
}

private func sourceLinterArray(_ value: JSON?) throws(Rule_Model::Rule.Source.Reason) -> [JSON] {
    guard let value, let array = value.array else {
        throw .init(code: "malformed-output", detail: "expected array")
    }
    return array
}

private func sourceLinterStrings(_ value: JSON?) throws(Rule_Model::Rule.Source.Reason) -> [Swift.String] {
    try sourceLinterArray(value).map(sourceLinterString)
}

private func sourceLinterString(_ value: JSON?) throws(Rule_Model::Rule.Source.Reason) -> Swift.String {
    guard let value else { throw .init(code: "malformed-output", detail: "missing string") }
    do throws(JSON.Error) { return try Swift.String(json: value) } catch {
        throw .init(code: "malformed-output", detail: "expected string")
    }
}

private func sourceLinterInt(_ value: JSON?) throws(Rule_Model::Rule.Source.Reason) -> Swift.Int {
    guard let value else { throw .init(code: "malformed-output", detail: "missing integer") }
    do throws(JSON.Error) { return try Swift.Int(json: value) } catch {
        throw .init(code: "malformed-output", detail: "expected integer")
    }
}

private func sourceLinterBool(_ value: JSON?) throws(Rule_Model::Rule.Source.Reason) -> Swift.Bool {
    guard let value else { throw .init(code: "malformed-output", detail: "missing boolean") }
    do throws(JSON.Error) { return try Swift.Bool(json: value) } catch {
        throw .init(code: "malformed-output", detail: "expected boolean")
    }
}

private func sourceLinterUnmeasured(
    engine: Rule_Model::Rule.Source.Engine.ID,
    subject: Rule_Model::Rule.Source.Subject,
    rules: [Rule_Model::Rule.Source.Rule.ID],
    files: [Swift.String],
    code: Swift.String,
    detail: Swift.String
) -> Rule_Model::Rule.Source.Measurement {
    .init(
        engine: engine,
        subject: subject,
        activeRules: rules,
        applicableRules: [],
        files: files,
        verdict: .unmeasured([.init(code: code, detail: detail)])
    )
}
