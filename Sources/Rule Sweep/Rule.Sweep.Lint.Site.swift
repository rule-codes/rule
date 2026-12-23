#if Command
    internal import Cardinal
    package import Git
    package import JSON
    import Product_Macro
    package import Rule
    internal import Sweep

    extension Rule.Sweep.Lint {
        @Memberwise
        package struct Site: Swift.Sendable, Swift.Hashable {
            package var tool: Swift.String
            package var rule: Swift.String
            package var severity: Swift.String
            package var file: Git.Path
            package var line: Swift.Int
            package var column: Swift.Int
            package var message: Swift.String
        }
    }

    extension Rule.Sweep.Lint.Site {
        package static let ceiling = 200

        package static let longest = 2_000

        package static let kept: Swift.Set<Swift.String> = ["error", "warning"]

        package init?(tool: Swift.String, rule: Swift.String, severity: Swift.String, finding: JSON, root: Swift.String) {
            let id = Swift.String(finding["fileID"]).split(separator: "\\", omittingEmptySubsequences: false).joined(separator: "/")
            let prefix = root.hasSuffix("/") ? root : root + "/"
            guard let file = Git.Path(rawValue: id.hasPrefix(prefix) ? Swift.String(id.dropFirst(prefix.count)) : id) else { return nil }
            self.init(
                tool: tool,
                rule: rule,
                severity: severity,
                file: file,
                line: Swift.Int(Swift.String(finding["line"])) ?? 0,
                column: Swift.Int(Swift.String(finding["column"])) ?? 0,
                message: Swift.String(Swift.String(finding["message"]).prefix(Self.longest))
            )
        }

        var written: Sweep::Sweep.Lint.Site {
            .init(
                tool: tool,
                rule: rule,
                severity: severity,
                file: file,
                line: Cardinal(UInt(clamping: line)),
                column: Cardinal(UInt(clamping: column)),
                message: message
            )
        }

        package static func ordered(_ sites: [Rule.Sweep.Lint.Site]) -> [Rule.Sweep.Lint.Site] {
            let sorted = sites.sorted { lhs, rhs in
                if (lhs.tool, lhs.rule, lhs.severity, lhs.file) != (rhs.tool, rhs.rule, rhs.severity, rhs.file) {
                    return (lhs.tool, lhs.rule, lhs.severity, lhs.file) < (rhs.tool, rhs.rule, rhs.severity, rhs.file)
                }
                return (lhs.line, lhs.column, lhs.message) < (rhs.line, rhs.column, rhs.message)
            }
            var held: [Swift.String: Swift.Int] = [:]
            return sorted.filter { site in
                let key = "\(site.tool)\u{0}\(site.rule)\u{0}\(site.severity)"
                held[key, default: 0] += 1
                return (held[key] ?? 0) <= ceiling
            }
        }
    }
#endif
