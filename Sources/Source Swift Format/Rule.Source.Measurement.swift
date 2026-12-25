#if Command
    import Git
    internal import Path
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Source.Measurement {
        package static func format(
            engine: Rule::Rule.Source.Engine.ID,
            subject: Rule::Rule.Source.Subject,
            rules: [Rule::Rule.Source.Check.ID],
            status: Swift.Int32,
            output: Swift.String,
            diagnostics: Swift.String
        ) -> Self {
            let files = sourceSwiftFormatFiles(subject)
            guard !files.isEmpty else {
                return sourceSwiftFormatUnmeasured(engine, subject, rules, "zero-files", "no files")
            }
            guard rules.count == 1, rules[0].engine == engine, rules[0].token == "format" else {
                return sourceSwiftFormatUnmeasured(
                    engine,
                    subject,
                    rules,
                    "rule-profile",
                    "swift-format requires its format predicate"
                )
            }
            guard output.isEmpty else {
                return sourceSwiftFormatUnmeasured(
                    engine,
                    subject,
                    rules,
                    "unexpected-output",
                    "swift-format wrote stdout"
                )
            }
            guard status == 0 || status == 1 else {
                return sourceSwiftFormatUnmeasured(
                    engine,
                    subject,
                    rules,
                    "engine-status",
                    "status \(status)"
                )
            }

            var records: [Swift.String] = []
            for line in diagnostics.split(separator: "\n", omittingEmptySubsequences: true) {
                if let last = records.last, sourceSwiftFormatQuoteIsOpen(last),
                    !sourceSwiftFormatIsHeader(line)
                {
                    records[records.index(before: records.endIndex)] = last + "\n" + line
                } else {
                    records.append(Swift.String(line))
                }
            }
            if let last = records.last, last.contains("\n"), sourceSwiftFormatQuoteIsOpen(last) {
                return sourceSwiftFormatUnmeasured(engine, subject, rules, "malformed-output", last)
            }

            var findings: [Rule::Rule.Source.Finding] = []
            var identities: [Swift.String: Rule::Rule.Source.Finding] = [:]
            for line in records where !sourceSwiftFormatIsContext(line) {
                guard
                    let finding = sourceSwiftFormatFinding(
                        Swift.String(line),
                        engine: engine,
                        files: files,
                        rules: rules
                    )
                else {
                    return sourceSwiftFormatUnmeasured(
                        engine,
                        subject,
                        rules,
                        "malformed-output",
                        Swift.String(line)
                    )
                }
                let identity = sourceSwiftFormatIdentity(finding)
                if let seen = identities[identity] {
                    guard seen == finding else {
                        return sourceSwiftFormatUnmeasured(
                            engine,
                            subject,
                            rules,
                            "conflicting-duplicate-finding",
                            Swift.String(line)
                        )
                    }
                    continue
                }
                identities[identity] = finding
                findings.append(finding)
            }
            guard (status == 0) == findings.isEmpty else {
                return sourceSwiftFormatUnmeasured(
                    engine,
                    subject,
                    rules,
                    "engine-status-mismatch",
                    "status and findings disagree"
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
            return Self(
                engine: engine,
                subject: subject,
                rules: .init(active: rules, applicable: rules),
                files: files,
                observations: observations,
                repairs: Rule::Rule.Source.Repair.Evidence.refusals(for: findings),
                verdict: findings.isEmpty ? .clean : .findings(findings)
            )
        }
    }

    private func sourceSwiftFormatFinding(
        _ line: Swift.String,
        engine: Rule::Rule.Source.Engine.ID,
        files: [Swift.String],
        rules: [Rule::Rule.Source.Check.ID]
    ) -> Rule::Rule.Source.Finding? {
        let fields = sourceSwiftFormatFields(Swift.Substring(line))
        guard fields.count == 5,
            let lineNumber = Swift.Int(fields[1]), lineNumber > 0,
            let column = Swift.Int(fields[2]), column > 0
        else { return nil }
        let file = Swift.String(fields[0])
        guard files.contains(file), sourceSwiftFormatTrim(fields[3]) == "error" else { return nil }
        let message = sourceSwiftFormatTrim(fields[4])
        guard message.first == "[", let end = message.firstIndex(of: "]") else { return nil }
        let token = Swift.String(message[message.index(after: message.startIndex)..<end])
        guard rules.count == 1 else { return nil }
        let rule = rules[0]
        let detail = sourceSwiftFormatTrim(message[message.index(after: end)...])
        let path: Path
        do throws(Path.Error) { path = try Path(validating: file) } catch { return nil }
        return Rule::Rule.Source.Finding(
            rule: rule,
            diagnostic: .init(
                location: .init(fileID: file, filePath: path, line: Text.Line.Number(UInt(lineNumber)), column: Text.Line.Column(_unchecked: Cardinal(UInt(column)))),
                severity: .error,
                identifier: token,
                message: detail
            ),
            repair: .unavailable(.init(code: "repair-evidence-unavailable", detail: file))
        )
    }

    private func sourceSwiftFormatFields(_ record: Swift.Substring) -> [Swift.Substring] {
        var start = record.startIndex
        while let colon = record[start...].firstIndex(of: ":") {
            let rest = record[record.index(after: colon)...]
                .split(separator: ":", maxSplits: 3, omittingEmptySubsequences: false)
            if rest.count == 4, Swift.Int(rest[0]) != nil, Swift.Int(rest[1]) != nil {
                return [record[..<colon]] + rest
            }
            start = record.index(after: colon)
        }
        return record.split(separator: ":", maxSplits: 4, omittingEmptySubsequences: false)
    }

    private func sourceSwiftFormatQuoteIsOpen(_ record: Swift.String) -> Swift.Bool {
        let fields = sourceSwiftFormatFields(Swift.Substring(record))
        guard fields.count == 5 else { return false }
        return fields[4].count(where: { $0 == "'" }) % 2 == 1
    }

    private func sourceSwiftFormatIsHeader<S: Swift.StringProtocol>(_ line: S) -> Swift.Bool {
        let fields = sourceSwiftFormatFields(Swift.Substring(line))
        return fields.count == 5 && Swift.Int(fields[1]) != nil && Swift.Int(fields[2]) != nil
            && sourceSwiftFormatTrim(fields[4]).first == "["
    }

    private func sourceSwiftFormatIsContext(_ record: Swift.String) -> Swift.Bool {
        let fields = sourceSwiftFormatFields(Swift.Substring(record))
        guard fields.count == 5, Swift.Int(fields[1]) != nil, Swift.Int(fields[2]) != nil else {
            return false
        }
        let severity = sourceSwiftFormatTrim(fields[3])
        return (severity == "note" || severity == "warning")
            && sourceSwiftFormatTrim(fields[4]).first != "["
    }

    private func sourceSwiftFormatIdentity(_ finding: Rule::Rule.Source.Finding) -> Swift.String {
        let location = finding.diagnostic.location
        return [
            finding.rule.engine.token,
            finding.rule.token,
            location.file.path?.string ?? location.file.id,
            location.line.description,
            location.column.description,
            finding.diagnostic.identifier,
            finding.diagnostic.message,
        ].joined(separator: "\u{0}")
    }

    private func sourceSwiftFormatTrim<S: Swift.StringProtocol>(_ value: S) -> Swift.String {
        Swift.String(value.drop(while: { $0 == " " || $0 == "\t" }))
    }

    private func sourceSwiftFormatUnmeasured(
        _ engine: Rule::Rule.Source.Engine.ID,
        _ subject: Rule::Rule.Source.Subject,
        _ rules: [Rule::Rule.Source.Check.ID],
        _ code: Swift.String,
        _ detail: Swift.String
    ) -> Rule::Rule.Source.Measurement {
        .init(
            engine: engine,
            subject: subject,
            rules: .init(active: rules, applicable: []),
            files: subject.paths(of: .swift).map(\.description),
            verdict: .unmeasured([.init(code: code, detail: detail)])
        )
    }

    extension Rule.Source.Measurement {
        package func admitting(retroactiveRefinementsFrom text: (Swift.String) -> Swift.String?) -> Self {
            guard case .findings(let findings) = verdict,
                findings.contains(where: { $0.diagnostic.identifier == "AvoidRetroactiveConformances" })
            else { return self }
            var trees: [Swift.String: SourceFileSyntax] = [:]
            func tree(_ path: Path::Path) -> SourceFileSyntax? {
                let name = path.description
                if let cached = trees[name] { return cached }
                guard let source = text(name) else { return nil }
                let parsed = Parser.parse(source: source)
                trees[name] = parsed
                return parsed
            }
            let protocols = SourceRetroactiveProtocols(viewMode: .sourceAccurate)
            for file in files { if let parsed = Path::Path(checking: file).flatMap(tree) { protocols.walk(parsed) } }

            let kept = findings.filter { finding in
                guard finding.diagnostic.identifier == "AvoidRetroactiveConformances",
                    let file = finding.diagnostic.location.file.path, let parsed = tree(file)
                else { return true }
                let converter = SourceLocationConverter(fileName: file.description, tree: parsed)
                let line = Swift.Int(finding.diagnostic.location.line.underlying)
                let finder = SourceRetroactiveExtension(converter: converter, line: line)
                finder.walk(parsed)
                guard let found = finder.found else { return true }
                return !protocols.admits(found)
            }
            guard kept.count != findings.count else { return self }
            let reported = Swift.Set(
                (kept + suppressions).compactMap { finding in
                    finding.diagnostic.location.file.path.map { Self.key(finding.rule, $0) }
                }
            )
            return Self(
                engine: engine,
                subject: subject,
                rules: rules,
                files: files,
                observations: observations,
                suppressions: suppressions,
                repairs: repairs.filter { evidence in Path::Path(checking: evidence.file).map { reported.contains(Self.key(evidence.rule, $0)) } ?? false },
                controls: controls,
                verdict: kept.isEmpty ? .clean : .findings(kept)
            )
        }

        private static func key(_ rule: Rule.Source.Check.ID, _ file: Path::Path) -> Swift.String {
            rule.engine.token + "\u{0}" + rule.token + "\u{0}" + file.description
        }
    }

    private final class SourceRetroactiveProtocols: SyntaxVisitor {
        var inherited: [Swift.String: [Swift.String]] = [:]
        private var scope: [Swift.String] = []

        override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
            scope.append(node.extendedType.trimmedDescription)
            return .visitChildren
        }
        override func visitPost(_ node: ExtensionDeclSyntax) { scope.removeLast() }
        override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
            scope.append(node.name.text)
            return .visitChildren
        }
        override func visitPost(_ node: StructDeclSyntax) { scope.removeLast() }
        override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
            scope.append(node.name.text)
            return .visitChildren
        }
        override func visitPost(_ node: EnumDeclSyntax) { scope.removeLast() }
        override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
            scope.append(node.name.text)
            return .visitChildren
        }
        override func visitPost(_ node: ClassDeclSyntax) { scope.removeLast() }

        override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
            let path = (scope + [node.name.text]).joined(separator: ".").filter { $0 != "`" }
            inherited[path] = (node.inheritanceClause?.inheritedTypes ?? []).map {
                $0.type.trimmedDescription.filter { $0 != "`" }
            }
            return .skipChildren
        }

        private func declared(_ name: Swift.String) -> Swift.String? {
            if inherited[name] != nil { return name }
            return inherited.keys.sorted().first { $0.hasSuffix("." + name) || name.hasSuffix("." + $0) }
        }

        private func ancestors(of name: Swift.String) -> [Swift.String] {
            var seen: Swift.Set<Swift.String> = []
            var found: [Swift.String] = []
            var pending = [name]
            while let next = pending.popLast() {
                guard let path = declared(next), seen.insert(path).inserted else { continue }
                for parent in inherited[path] ?? [] {
                    found.append(parent)
                    pending.append(parent)
                }
            }
            return found
        }

        private static func suffixes(of name: Swift.String) -> [Swift.String] {
            name.indices.compactMap { name[$0] == "." ? Swift.String(name[name.index(after: $0)...]) : nil }
        }

        func admits(_ found: (retroactive: [Swift.String], own: [Swift.String])) -> Swift.Bool {
            let ancestors = Swift.Set(found.own.flatMap { ancestors(of: $0) })
            let named = ancestors.union(ancestors.flatMap(Self.suffixes))
            return !found.retroactive.isEmpty
                && found.retroactive.allSatisfy { target in
                    named.contains(target) || Self.suffixes(of: target).contains(where: ancestors.contains)
                }
        }
    }

    private final class SourceRetroactiveExtension: SyntaxVisitor {
        let converter: SourceLocationConverter
        let line: Swift.Int
        var found: (retroactive: [Swift.String], own: [Swift.String])?

        init(converter: SourceLocationConverter, line: Swift.Int) {
            self.converter = converter
            self.line = line
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
            let start = converter.location(for: node.positionAfterSkippingLeadingTrivia).line
            let end = converter.location(for: node.memberBlock.leftBrace.positionAfterSkippingLeadingTrivia).line
            guard (start...end).contains(line), let clause = node.inheritanceClause else { return .visitChildren }
            var retroactive: [Swift.String] = []
            var own: [Swift.String] = []
            for inherited in clause.inheritedTypes {
                if let attributed = inherited.type.as(AttributedTypeSyntax.self),
                    attributed.attributes.contains(where: {
                        $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "retroactive"
                    })
                {
                    retroactive.append(attributed.baseType.trimmedDescription.filter { $0 != "`" })
                } else {
                    own.append(inherited.type.trimmedDescription.filter { $0 != "`" })
                }
            }
            found = (retroactive, own)
            return .skipChildren
        }
    }
#endif
