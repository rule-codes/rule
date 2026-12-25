#if Command
    package import Rule

    extension Rule.Reason {
        package struct Judged {
            package let counted: [Rule.Reason]
            package let refused: [(reason: Rule.Reason, fault: Fault)]
        }
    }

    extension Rule.Reason.Judged {
        package init(_ reasons: [Rule.Reason], at places: Swift.Set<Rule.Reason.Place>) {
            var counted: [Rule.Reason] = []
            var refused: [(reason: Rule.Reason, fault: Rule.Reason.Fault)] = []
            for reason in reasons {
                if let fault = reason.fault(at: places) { refused.append((reason, fault)) } else { counted.append(reason) }
            }
            self.init(counted: counted, refused: refused)
        }

        package func reason(at place: Rule.Reason.Place) -> Rule.Reason? {
            counted.first { $0.place == place }
        }

        package func fault(at place: Rule.Reason.Place) -> Rule.Reason.Fault? {
            guard reason(at: place) == nil else { return nil }
            let exact = refused.first { $0.reason.place == place }
            return (exact ?? refused.first { $0.fault == .changed && $0.reason.place.name == place.name })?.fault
        }

        package func said(at place: Rule.Reason.Place) -> Swift.String {
            if let reason = reason(at: place) { return "\(reason.claim.spelled): \(reason.text)" }
            return fault(at: place).map { "a reason that does not count: \($0.spelled)" } ?? "no reason"
        }

        package var summary: Swift.String {
            let causes = Rule.Reason.Fault.allCases.compactMap { fault in
                let count = refused.count { $0.fault == fault }
                return count == 0 ? nil : "\(count): \(fault.spelled)"
            }
            return "reasons that count: \(counted.count); that do not: \(refused.count)" + (causes.isEmpty ? "" : " (\(causes.joined(separator: "; ")))")
        }
    }
#endif
