#if Command
    import Object_Code
    import Rule

    extension Rule.Application.Secrets {
        struct Entry: Swift.Hashable {
            let kind: Kind
            let function: Swift.String
            let line: Swift.String
            let what: Swift.String
        }
    }

    extension Rule.Application.Secrets.Entry {
        static func entries(_ verdict: `Object Code`.Secret.Verdict, names: [Swift.String: Swift.String]) -> [Self] {
            let entries = verdict.findings.map { finding in
                Self(
                    kind: kind(finding.kind),
                    function: names[finding.function] ?? finding.function,
                    line: finding.line.map { "\(Rule.Application.Hidden.relative($0.file)):\($0.line)" } ?? "(no line)",
                    what: what(finding.kind, names: names)
                )
            }
            return Swift.Set(entries).sorted {
                ($0.kind.rawValue, $0.line, $0.function, $0.what) < ($1.kind.rawValue, $1.line, $1.function, $1.what)
            }
        }

        static func symbols(_ kind: `Object Code`.Secret.Finding.Kind) -> [Swift.String] {
            if case .unknown(.call(let symbol)) = kind { [symbol] } else { [] }
        }

        private static func kind(_ kind: `Object Code`.Secret.Finding.Kind) -> Kind {
            switch kind {
            case .branch: .branch
            case .address: .address
            case .time: .time
            case .trap: .trap
            case .unknown: .unknown
            case .release: .release
            }
        }

        private static func what(_ kind: `Object Code`.Secret.Finding.Kind, names: [Swift.String: Swift.String]) -> Swift.String {
            guard case .unknown(let unknown) = kind else { return "" }
            return switch unknown {
            case .call(let symbol): "a call outside the build is given a secret: \(names[symbol] ?? symbol)"
            case .indirect: "a call through a pointer is given a secret"
            case .pointer: "a pointer with too many or no known origins, while memory holds a secret"
            case .extent: "a secret is written to the stack without a visible bound"
            case .instruction: "an instruction that is not known is given a secret"
            case .depth: "the calls go deeper than is followed"
            }
        }
    }
#endif
