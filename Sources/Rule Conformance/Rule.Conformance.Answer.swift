#if Command
    package import Rule

    extension Rule.Conformance {
        package enum Answer: Sendable, Hashable {
            case holds
            case missing
            case absent
            case unknown(Swift.String)
        }
    }

    extension Rule.Conformance.Answer {
        package static func reading(_ diagnostics: [Rule.Conformance.Diagnostic], question: Rule.Conformance.Question) -> Self? {
            if diagnostics.contains(where: { !$0.error && $0.message.contains(Rule.Conformance.Probe.absent) }) { return .absent }
            let errors = diagnostics.filter(\.error)
            guard let first = errors.first else { return nil }
            if errors.contains(where: { $0.refuses(question.conformance) }) { return .missing }
            return .unknown(first.message)
        }

        package var spelled: Swift.String {
            switch self {
            case .holds: "holds"
            case .missing: "missing"
            case .absent: "absent"
            case .unknown: "unknown"
            }
        }
    }
#endif
