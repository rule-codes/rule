#if Command
    import JSON
    import Rule

    extension Rule.Application.Tag {
        struct Swept: Swift.Sendable, Swift.Equatable {
            var built: [Swift.String: Check]
            var allocations: [Swift.String: Check]

            init(built: [Swift.String: Check] = [:], allocations: [Swift.String: Check] = [:]) {
                self.built = built
                self.allocations = allocations
            }
        }
    }

    extension Rule.Application.Tag.Swept {
        static let location: Swift.String = "https://rule.codes/repositories/checks.json"

        static let kind: Swift.String = "linux"

        init(_ text: Swift.String) throws(Rule::Rule.Error) {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(text)
            } catch {
                throw .configuration("census's checks are not JSON: \(error)")
            }
            guard let checks = document.rows(named: "checks") else {
                throw .configuration("census's checks hold no checks array")
            }
            self.init()
            for row in checks {
                guard
                    let repository = Swift.String(row["repository"] as JSON?)?.lowercased(),
                    let kind = Swift.String(row["kind"] as JSON?),
                    let head = Swift.String(row["head"] as JSON?),
                    let state = Swift.String(row["state"] as JSON?)
                else { continue }
                let check = Check(head: head, state: state, detail: Swift.String(row["detail"] as JSON?) ?? "")
                switch kind {
                case Self.kind: built[repository] = check
                case "allocations": allocations[repository] = check
                default: break
                }
            }
        }

        private static func repository(_ name: Swift.String) -> Swift.String {
            "\(Rule.organization)/\(name)".lowercased()
        }

        func head(of name: Swift.String) -> Swift.String? {
            built[Self.repository(name)]?.head
        }

        func reasons(_ name: Swift.String, at sha: Swift.String) -> [Swift.String] {
            let repository = Self.repository(name)
            var reasons: [Swift.String] = []
            if let check = built[repository] {
                if !check.passed { reasons.append("the \(Self.kind) sweep: \(check.state): \(check.detail)") }
            } else {
                reasons.append("no \(Self.kind) sweep built it")
            }
            if let check = allocations[repository] {
                if !check.passed {
                    reasons.append("allocations: \(check.state): \(check.detail)")
                } else if check.head != sha {
                    reasons.append("allocations: it read \(check.head.prefix(7)), not this commit")
                }
            } else {
                reasons.append("allocations: no check")
            }
            return reasons
        }
    }
#endif
