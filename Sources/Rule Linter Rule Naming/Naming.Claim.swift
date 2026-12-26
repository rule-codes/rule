#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    public import Package
    internal import Rule_Definitions

    extension Lint.Rule {
        public func `sparing claimed root`(_ claim: Package.Concept) -> Lint.Rule {
            Lint.Rule(
                id: id,
                default: severity.default,
                suppression: suppression,
                definition: definition,
                controls: controls,
                observe: { (source: borrowing Lint.Source.Parsed, severity) in
                    let observation = self.observe(source, severity)
                    guard !observation.findings.isEmpty else { return observation }
                    let message = Naming.Claim.fileMessage(of: claim, path: source.address)
                    let kept = observation.findings.filter { finding in
                        finding.identifier != "path name grammar" || finding.message != message
                    }
                    return Lint.Rule.Observation(
                        findings: kept,
                        coverage: observation.coverage,
                        applicability: observation.applicability
                    )
                },
                repair: repair
            )
        }
    }

    extension Naming {
        internal enum Claim {}
    }

    extension Naming.Claim {
        internal static func fileMessage(of claim: Package.Concept, path: Path::Path) -> Swift::String? {
            guard let filename = path.portable.split(separator: "/").last, filename.hasSuffix(".swift") else { return nil }
            let full = Swift::String(filename.dropLast(".swift".count))
            var basename = full
            if let plusIndex = basename.firstIndex(of: "+") {
                basename = Swift::String(basename[basename.startIndex..<plusIndex])
            }
            if let whereRange = basename.range(of: " where ") {
                basename = Swift::String(basename[basename.startIndex..<whereRange.lowerBound])
            }
            guard let segment = basename.split(separator: ".").first.map(Swift::String.init) else { return nil }
            let words = segment.split(separator: " ").map(Swift::String.init)
            guard let first = words.first, Package.Concept(type: [first]) == claim,
                !words.dropFirst().contains(where: { namingWordIsCompound($0, words: []) })
            else { return nil }
            return Guidance.Rule<Lint.Place>.`path name grammar`.message(case: "file name", ["segment": segment, "basename": full])
        }

    }
#endif
