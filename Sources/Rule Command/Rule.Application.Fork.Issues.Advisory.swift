#if Command
    import JSON
    import Rule

    extension Rule.Application.Fork.Issues {
        struct Advisory: Sendable, Equatable {
            var id: Swift.String
            var severity: Swift.String
            var summary: Swift.String
            var address: Swift.String
            var patched: [Swift.String]
        }
    }

    extension Rule.Application.Fork.Issues.Advisory {
        init?(_ json: JSON) {
            let id = Swift.String(json["ghsa_id"])
            guard !id.isEmpty else { return nil }
            let versions = (json["vulnerabilities"].array ?? []).flatMap { vulnerability in
                Swift.String(vulnerability["patched_versions"]).split { !($0.isASCII && ($0.isNumber || $0.isLetter || $0 == ".")) }.map(Swift.String.init)
            }
            self.init(
                id: id,
                severity: Swift.String(json["severity"]),
                summary: Swift.String(json["summary"]),
                address: Swift.String(json["html_url"]),
                patched: versions.compactMap(Rule.Application.Fork.Issues.Release.version)
            )
        }

        func isRepaired(by tag: Swift.String) -> Swift.Bool {
            Rule.Application.Fork.Issues.Release.version(tag).map(patched.contains) ?? false
        }

        var line: Swift.String { "- [\(id)](\(address)), severity \(severity.isEmpty ? "not stated" : severity): \(summary)\n" }
    }
#endif
