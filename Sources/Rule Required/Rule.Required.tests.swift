#if Command
    import Git
    package import Rule
    import Rule_Index

    extension Rule.Required {
        static func tests(in input: Input, laws: Laws) -> [Test] {
            struct Part {
                let file: Git::Git.Path
                let span: Span
            }
            var spans: [Swift.String: [Span]] = [:]
            for (file, text) in input.tests { spans[file] = Self.spans(in: text) }
            for (file, text) in input.sources where input.records[file]?.contains(where: { laws.suites[$0.symbol.identifier] != nil }) == true {
                spans[file] = Self.spans(in: text)
            }
            var own: Swift.Set<Swift.String> = []
            for file in input.tests.keys {
                for occurrence in input.records[file] ?? []
                where occurrence.roles.contains(.definition) && laws.suites[occurrence.symbol.identifier] == nil {
                    own.insert(occurrence.symbol.identifier)
                }
            }
            var parts: [Swift.String: Part] = [:]
            for (file, spans) in spans {
                guard let path = Git::Git.Path(rawValue: file) else { continue }
                let byLine = Dictionary(grouping: spans, by: \.line)
                for occurrence in input.records[file] ?? [] where occurrence.roles.contains(.definition) && !occurrence.roles.contains(.implicit) {
                    let name = base(occurrence.symbol.name)
                    guard let span = byLine[occurrence.line]?.first(where: { $0.name == name }), span.role == .helper else { continue }
                    let identifier = occurrence.symbol.identifier
                    guard input.tests[file] != nil || laws.suites[identifier] != nil else { continue }
                    parts[identifier] = .init(file: path, span: span)
                }
            }

            func uses(_ part: Part) -> [Rule.Index.Occurrence] {
                (input.records[part.file.description] ?? []).filter { part.span.lines.contains($0.line) && !$0.roles.contains(.definition) }
            }

            var tests: [Test] = []
            for (file, spans) in spans.sorted(by: { $0.key < $1.key }) where input.records[file] != nil && input.tests[file] != nil {
                guard let path = Git::Git.Path(rawValue: file) else { continue }
                for span in spans where span.role == .test {
                    var used: Swift.Set<Swift.String> = []
                    var written: Swift.Set<Swift.String> = []
                    var words: Swift.Set<Swift.String> = []
                    var expects = span.expects
                    var refuses = span.refuses
                    var compares = span.compares
                    var waiting = [Part(file: path, span: span)]
                    var seen: Swift.Set<Swift.String> = []
                    while let part = waiting.popLast() {
                        for occurrence in uses(part) {
                            let identifier = occurrence.symbol.identifier
                            if !own.contains(identifier) { used.insert(identifier) }
                            words.insert(base(occurrence.symbol.name))
                            if occurrence.roles.contains(.write) { written.insert(identifier) }
                            guard let helper = parts[identifier], seen.insert(identifier).inserted else { continue }
                            expects = expects || helper.span.expects
                            refuses = refuses || helper.span.refuses
                            compares = compares || helper.span.compares
                            waiting.append(helper)
                        }
                    }
                    tests.append(
                        .init(
                            name: span.name,
                            file: path,
                            line: span.line,
                            uses: used,
                            writes: written,
                            words: words,
                            expects: expects,
                            refuses: refuses,
                            compares: compares,
                            body: span.body
                        )
                    )
                }
            }
            return tests
        }
    }
#endif
