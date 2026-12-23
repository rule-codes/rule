#if Command
    package import Rule
    import Standard_Library_Extensions

    import struct Swift.String

    extension Rule.CI.Validation {
        package struct Readme: Validator {
            package let rules: [Code] = [
                "README-016",
                "README-017",
                "README-026",
                "README-117",
                "README-137",
                "README-138",
                "README-150",
                "README-151",
                "README-161",
                "README-family-unset",
                "README-presence",
                "README-read-failed",
            ]
            package let family: String?

            package init(family: String? = nil) {
                self.family = family
            }
        }
    }

    extension Rule.CI.Validation.Readme {
        static func readmePath(family: Family, repository: Rule::Rule.Repository.Slug) -> String {
            guard family == .profile else { return "README.md" }
            let lastComponent = repository.description.split(separator: "/").last.map(String.init) ?? repository.description
            return lastComponent == ".github"
                ? "profile/README.md"
                : ".github/profile/README.md"
        }

        static func strippingCodeBlocks(_ text: String) -> String {
            var result = ""
            var cursor = text.startIndex
            for match in fencedBlock.matches(in: text) {
                result += text[cursor..<match.range.lowerBound]
                cursor = match.range.upperBound
            }
            result += text[cursor...]
            return result
        }

        static func splitLines(_ text: String) -> [Substring] {
            var lines: [Substring] = []
            var start = text.startIndex
            var index = text.startIndex
            while index < text.endIndex {
                let character = text[index]
                if character == "\n" || character == "\r" || character == "\r\n" {
                    lines.append(text[start..<index])
                    index = text.index(after: index)
                    start = index
                } else {
                    index = text.index(after: index)
                }
            }
            if start < text.endIndex { lines.append(text[start...]) }
            return lines
        }

        static func prefix(_ text: some StringProtocol, _ limit: Int) -> String {
            var starts = 0
            var end = text.utf8.endIndex
            for index in text.utf8.indices where text.utf8[index] & 0xC0 != 0x80 {
                if starts == limit {
                    end = index
                    break
                }
                starts += 1
            }
            return String(decoding: text.utf8[..<end], as: UTF8.self)
        }

        static func universal(
            _ repository: Rule::Rule.Repository.Slug,
            name: String,
            content: String
        ) -> [Rule::Rule.CI.Validation.Finding] {
            typealias Finding = Rule::Rule.CI.Validation.Finding
            var findings: [Rule.CI.Validation.Finding] = []
            let lines = splitLines(content)
            let nonblank = lines.filter {
                !$0.trimmedWhitespace.isEmpty
            }
            let stripped = strippingCodeBlocks(content)
            let h1Count = splitLines(stripped)
                .count { h1Line.firstMatch(in: String($0)) != nil }
            if h1Count == 0 {
                findings.append(
                    Rule.CI.Validation.Finding(
                        repository: repository,
                        rule: "README-017",
                        message: "\(name): missing H1 title (first heading must be `# `)"
                    )
                )
            } else if h1Count > 1 {
                findings.append(
                    Rule.CI.Validation.Finding(
                        repository: repository,
                        rule: "README-017",
                        message: "\(name): \(h1Count) H1 headings found; exactly one required"
                    )
                )
            }
            if let first = nonblank.first, h1Line.firstMatch(in: String(first)) == nil {
                findings.append(
                    Rule.CI.Validation.Finding(
                        repository: repository,
                        rule: "README-017",
                        message: "\(name): first non-empty line is not H1 "
                            + "(got \(Rule::Rule.CI.Validation.Retired.quoted(prefix(first, 80))))"
                    )
                )
            }
            if let match = forbiddenRuleID.firstMatch(in: stripped) {
                findings.append(
                    Rule.CI.Validation.Finding(
                        repository: repository,
                        rule: "README-026",
                        message: "\(name): contains internal rule-ID citation \(match.whole) "
                            + "(forbidden in published READMEs)"
                    )
                )
            }
            return findings
        }

        static func familyE(
            _ subject: Rule::Rule.CI.Validation.Subject,
            name: String,
            content: String
        ) -> [Rule::Rule.CI.Validation.Finding] {
            typealias Finding = Rule::Rule.CI.Validation.Finding
            var findings: [Rule.CI.Validation.Finding] = []
            let repository =
                subject.repository.description.split(separator: "/").last.map(String.init)
                ?? subject.repository.description
            let lines = splitLines(content)
            if let first = lines.first(where: { !$0.trimmedWhitespace.isEmpty }),
                String(first).trimmedWhitespace != "# \(repository)"
            {
                findings.append(
                    Rule.CI.Validation.Finding(
                        repository: subject.repository,
                        rule: "README-161",
                        message: "\(name): first line is "
                            + Rule::Rule.CI.Validation.Retired.quoted(prefix(first, 80))
                            + "; it must be `# \(repository)`"
                    )
                )
            }
            for forbidden in ["## Roadmap", "## TODO", "## Changelog"]
            where content.contains(forbidden) {
                findings.append(
                    Rule.CI.Validation.Finding(
                        repository: subject.repository,
                        rule: "README-016",
                        message: "\(name): contains forbidden section "
                            + Rule::Rule.CI.Validation.Retired.quoted(forbidden)
                    )
                )
            }
            return findings
        }

        static func familyC(
            _ repository: Rule::Rule.Repository.Slug,
            name: String,
            content: String
        ) -> [Rule::Rule.CI.Validation.Finding] {
            typealias Finding = Rule::Rule.CI.Validation.Finding
            var findings: [Rule.CI.Validation.Finding] = []
            if content.contains("## Installation") {
                findings.append(
                    Rule.CI.Validation.Finding(
                        repository: repository,
                        rule: "README-137",
                        message: "\(name): process README has `## Installation` section (forbidden)"
                    )
                )
            }
            if content.hasPrefix("![") {
                findings.append(
                    Rule.CI.Validation.Finding(
                        repository: repository,
                        rule: "README-137",
                        message: "\(name): process README has badges (forbidden)"
                    )
                )
            }
            if content.contains("## Quick Start") {
                findings.append(
                    Rule.CI.Validation.Finding(
                        repository: repository,
                        rule: "README-137",
                        message: "\(name): process README has `## Quick Start` (forbidden)"
                    )
                )
            }
            let lineCount = splitLines(content).count
            if lineCount > 80 {
                findings.append(
                    Rule.CI.Validation.Finding(
                        repository: repository,
                        rule: "README-138",
                        message: "\(name): process README is \(lineCount) lines (>80 suggests "
                            + "content should relocate per [README-138])"
                    )
                )
            }
            return findings
        }

        static func familyF(
            _ repository: Rule::Rule.Repository.Slug,
            name: String,
            content: String
        ) -> [Rule::Rule.CI.Validation.Finding] {
            typealias Finding = Rule::Rule.CI.Validation.Finding
            var findings: [Rule.CI.Validation.Finding] = []
            let extraH2 = splitLines(content).filter {
                h2Line.firstMatch(in: String($0)) != nil && !$0.contains("## License")
            }
            if let first = extraH2.first {
                findings.append(
                    Rule.CI.Validation.Finding(
                        repository: repository,
                        rule: "README-150",
                        message: "\(name): Family F README has extra ## sections "
                            + "(first: \(Rule::Rule.CI.Validation.Retired.quoted(prefix(first, 60)))); "
                            + "should be H1 + status blockquote only"
                    )
                )
            }
            if let match = statusLine.firstMatch(in: content),
                let status = match.groups[1]?.trimmedWhitespace,
                !statusValues.contains(status)
            {
                findings.append(
                    Rule.CI.Validation.Finding(
                        repository: repository,
                        rule: "README-151",
                        message:
                            "\(name): Family F status \(Rule::Rule.CI.Validation.Retired.quoted(status)) "
                            + "not in canonical set \(Rule::Rule.CI.Validation.Retired.list(statusValues.sorted()))"
                    )
                )
            }
            return findings
        }

        static func familyG(
            _ repository: Rule::Rule.Repository.Slug,
            name: String,
            content: String
        ) -> [Rule::Rule.CI.Validation.Finding] {
            guard repository.description != "\(Rule.organization)/.github" else {
                return []
            }
            typealias Finding = Rule::Rule.CI.Validation.Finding
            var findings: [Rule.CI.Validation.Finding] = []
            for line in splitLines(content) where h2OrDeeper.firstMatch(in: String(line)) != nil {
                let heading = String(line).trimmedWhitespace
                guard heading != "## Start here" else { continue }
                findings.append(
                    Rule.CI.Validation.Finding(
                        repository: repository,
                        rule: "README-117",
                        message: "\(name): contains section "
                            + Rule::Rule.CI.Validation.Retired.quoted(heading)
                            + "; a profile's only section is `## Start here`"
                    )
                )
            }
            if content.contains("```") {
                findings.append(
                    Rule.CI.Validation.Finding(
                        repository: repository,
                        rule: "README-117",
                        message: "\(name): contains a code block"
                    )
                )
            }
            return findings
        }
    }

    extension Rule.CI.Validation.Readme {
        static let statusValues: Set<String> = [
            "Pre-implementation", "Namespace-reservation", "Unnecessary", "Archived",
        ]

        static let forbiddenRuleID = Rule.CI.Validation.Pattern(
            #"\[(README|MEM|DOC|API|MOD|PRIM|IMPL|PLAT|ARCH|TEST|SWIFT-TEST|BENCH|INST-TEST|"#
                + #"PATTERN|GH-REPO|SKILL|RES|EXP|BLOG|REFL|AUDIT|CONV|IDX|LEG|NL-WET|RL|"#
                + #"COPY|SEM|API-NAME|API-ERR|API-IMPL|API-LAYER|MEM-COPY|MEM-OWN|MEM-LIFE|"#
                + #"MEM-LINEAR|MEM-REF|MEM-SAFE|MEM-SEND|MEM-UNSAFE|MEM-SPAN|"#
                + #"INFRA|MOD-EXCEPT|CI|README-PROC|SOC|SUPER|HANDOFF|COLLAB|GIT|"#
                + #"FREVIEW|SAVE|DOC-MARKUP|RELEASE|META|REFL-PROC|SKILL-CREATE|"#
                + #"SKILL-LIFE|REFL-PROC)(?:-[A-Z][A-Z0-9]*)*-[0-9]+[a-z]?\]"#
        )

        static let h1Line = Rule.CI.Validation.Pattern(#"^#\s+\S"#)
        static let h2Line = Rule.CI.Validation.Pattern(#"^##\s+\S"#)
        static let h2OrDeeper = Rule.CI.Validation.Pattern(#"^#{2,6}\s+\S"#)
        static let fencedBlock = Rule.CI.Validation.Pattern(#"```.*?```"#, dotMatchesNewlines: true)
        static let statusLine = Rule.CI.Validation.Pattern(#">\s*\*\*Status:\s*([^*]+?)\*\*"#)

        package func findings(in subject: Rule.CI.Validation.Subject) throws(Rule.CI.Validation.Defect) -> [Rule.CI.Validation.Finding] {
            guard let family = family.flatMap(Family.init(rawValue:)) else {
                return [
                    Rule.CI.Validation.Finding(
                        repository: subject.repository,
                        rule: "README-family-unset",
                        message: "rule.codes' inventory states no readme family for the repository; "
                            + "cannot apply per-family rules; `rule codes readme --help` lists the families"
                    )
                ]
            }
            if family.isExempt {
                return []
            }

            let relative = Self.readmePath(family: family, repository: subject.repository)
            let content: String?
            do {
                content = try subject.text(at: relative)
            } catch {
                return [
                    Rule.CI.Validation.Finding(
                        repository: subject.repository,
                        rule: "README-read-failed",
                        message: "\(subject.path(relative)): could not be read"
                    )
                ]
            }
            guard let content else {
                if family == .placeholder {
                    return []
                }
                return [
                    Rule.CI.Validation.Finding(
                        repository: subject.repository,
                        rule: "README-presence",
                        message: "family=\(family) but README not found at expected path "
                            + relative
                    )
                ]
            }

            let name = relative.finalPathComponent
            var findings = Self.universal(subject.repository, name: name, content: content)
            switch family {
            case .package:
                findings += Self.familyE(subject, name: name, content: content)

            case .process:
                findings += Self.familyC(subject.repository, name: name, content: content)

            case .placeholder:
                findings += Self.familyF(subject.repository, name: name, content: content)

            case .profile:
                findings += Self.familyG(subject.repository, name: name, content: content)

            case .free, .vendored:
                break
            }
            return findings
        }
    }
#endif
