#if Command
    internal import Byte
    package import Lint
    package import Lint_Place
    internal import Path
    package import Rule
    internal import Rule_Definitions
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Catalog {
        package struct Entry: Sendable, Equatable {
            package let id: Lint.Rule.ID
            package let severity: Diagnostic.Severity
            package let message: Swift::String?
            package let sees: Swift::String?
            package let applies: Swift::Bool
            package let written: Swift::Set<Rule.Source.Kind>
            package let kinds: Swift::Set<Rule.Source.Kind>
            package let examples: [Example]

            package init(
                id: Lint.Rule.ID,
                severity: Diagnostic.Severity,
                message: Swift::String?,
                sees: Swift::String? = nil,
                applies: Swift::Bool = true,
                written: Swift::Set<Rule.Source.Kind>,
                kinds: Swift::Set<Rule.Source.Kind>,
                examples: [Example]
            ) {
                self.applies = applies
                self.written = written
                self.id = id
                self.severity = severity
                self.message = message
                self.sees = sees
                self.kinds = kinds
                self.examples = examples
            }
        }
    }

    extension Rule.Catalog.Entry {
        package init(_ configuration: Lint.Rule.Configuration, in repository: Lint.Place.Repository? = nil) {
            let rule = configuration.rule
            let severity = configuration.severity ?? rule.severity.default
            var message = rule.definition?.message()
            var written: Swift::Set<Rule.Source.Kind> = []
            var kinds: Swift::Set<Rule.Source.Kind> = []
            var examples: [Rule.Catalog.Example] = []
            let missed = Swift::Set(rule.definition?.examples.filter(\.isMissed).map(\.source) ?? [])
            let flagged = Swift::Set(rule.controls.filter { $0.expectation.count > 0 }.map(\.source))
            for control in rule.controls where control.applicability.isApplicable {
                let found = Self.observe(control, at: control.path, with: rule, severity: severity)
                guard control.expectation.count > 0 else {
                    if found.findings.isEmpty, found.applicability.isApplicable, !missed.contains(control.source) {
                        examples.append(.init(control))
                    }
                    continue
                }
                guard let first = found.findings.first else { continue }
                message = message ?? first.message
                let own = Rule.Catalog.kind(of: control.path)
                written.insert(own)
                kinds.insert(own)
                for kind in Rule.Source.Kind.allCases where !kinds.contains(kind) {
                    let moved = Self.observe(
                        control,
                        at: Rule.Catalog.relocating(control.path, to: kind),
                        with: rule,
                        severity: severity
                    )
                    if !moved.findings.isEmpty, moved.applicability.isApplicable { kinds.insert(kind) }
                }
            }
            let rank = { (example: Rule.Catalog.Example) -> Swift::Int in
                (flagged.contains(example.source) ? 4 : 0) + (example.facts.isEmpty ? 0 : 2)
                    + (written.isEmpty || written.contains(example.kind) ? 0 : 1)
            }
            examples = examples.enumerated()
                .sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }
                .map(\.element)
            if written.isEmpty {
                written = Swift::Set(examples.map(\.kind))
                kinds = written
            }
            self.init(
                id: rule.id,
                severity: severity,
                message: message,
                sees: rule.definition?.check.sees,
                applies: Self.applies(rule, in: repository),
                written: written,
                kinds: kinds,
                examples: examples
            )
        }

        private static func applies(_ rule: Lint.Rule, in repository: Lint.Place.Repository?) -> Swift::Bool {
            let controls = rule.controls.filter { $0.applicability.isApplicable }
            guard rule.definition != nil, let repository else { return !controls.isEmpty }
            let title = Lint.Source.Path("Sources/\(repository.words.joined(separator: " "))/Title.swift")
            return controls.contains { control in
                [control.path, title].contains { path in
                    Self.observe(control, at: path, in: repository, with: rule, severity: rule.severity.default).applicability.isApplicable
                }
            }
        }

        private static func observe(
            _ control: Lint.Rule.Control,
            at path: Lint.Source.Path,
            in repository: Lint.Place.Repository? = nil,
            with rule: Lint.Rule,
            severity: Diagnostic.Severity
        ) -> Lint.Rule.Observation {
            let placed = Lint.Rule.Control(
                id: control.id,
                source: control.source,
                path: path,
                expectation: control.expectation,
                applicability: control.applicability,
                license: control.license,
                files: control.files,
                documents: control.documents,
                packages: control.packages,
                repository: repository ?? control.repository
            )
            let file: Path::Path
            do throws(Path::Path.Error) {
                file = try Path::Path(validating: path.underlying)
            } catch {
                return Lint.Rule.Observation(
                    findings: [],
                    coverage: .unmeasured(.other(code: "control-path-invalid", detail: "\(control.id.underlying): \(error)"))
                )
            }
            var manager = Source.Manager()
            let fileID = manager.register(
                fileID: path.underlying,
                filePath: file,
                content: [Byte](utf8: control.source)
            )
            let tree = Parser.parse(source: control.source)
            let parsed = Lint.Source.Parsed(
                file: manager.file(for: fileID),
                path: path,
                tree: tree,
                converter: SourceLocationConverter(fileName: path.underlying, tree: tree),
                types: Lint.Brand.types(in: tree),
                index: placed.index(tree: tree) { Parser.parse(source: $0) }
            )
            return rule.observe(parsed, severity)
        }
    }

    extension Rule.Catalog.Entry {
        package var citation: Swift::String? { parts?.citation }

        package var statement: Swift::String? {
            guard let message else { return nil }
            return Self.sentence(parts?.description ?? message)
        }

        private var parts: (citation: Swift::String?, description: Swift::String)? {
            guard let message, message.hasPrefix("["), let close = message.firstIndex(of: "]") else { return nil }
            let tail = message[message.index(after: close)...]
            guard let colon = tail.firstRange(of: ": ") else { return nil }
            let citation = tail[..<colon.lowerBound].trimmingPrefix(while: \.isWhitespace)
            guard !citation.contains(where: \.isNewline), citation.count <= 80 else { return nil }
            return (citation.isEmpty ? nil : Swift::String(citation), Swift::String(tail[colon.upperBound...]))
        }

        static func sentence(_ text: Swift::String) -> Swift::String {
            let characters = Swift::Array(text)
            var code = false
            var depth = 0
            var index = 0
            while index < characters.count {
                let character = characters[index]
                if character == "`" { code.toggle() }
                if !code {
                    if character == "(" { depth += 1 }
                    if character == ")", depth > 0 { depth -= 1 }
                    if character == ".", depth == 0 {
                        var next = index + 1
                        while next < characters.count, characters[next].isWhitespace { next += 1 }
                        let ends = next == characters.count || (next > index + 1 && !characters[next].isLowercase)
                        var start = index
                        while start > 0, characters[start - 1].isLetter || characters[start - 1] == "." { start -= 1 }
                        let word = Swift::String(characters[start..<index]).lowercased()
                        if ends, !["e.g", "i.e", "etc", "vs", "cf"].contains(word) {
                            return Swift::String(characters[...index])
                        }
                    }
                }
                index += 1
            }
            return text
        }
    }
#endif
