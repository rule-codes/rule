#if Command
    import JSON
    import Rule

    extension Rule.Application.Tag {
        struct Readiness: Swift.Sendable, Swift.Equatable {
            var heads: [Swift.String: Swift.String]
            var missing: [Swift.String: [Swift.String]]

            init(heads: [Swift.String: Swift.String] = [:], missing: [Swift.String: [Swift.String]] = [:]) {
                self.heads = heads
                self.missing = missing
            }
        }
    }

    extension Rule.Application.Tag.Readiness {
        static let location: Swift.String = "https://rule.codes/repositories/ready.json"

        init(_ text: Swift.String) throws(Rule::Rule.Error) {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(text)
            } catch {
                throw .configuration("census's readiness is not JSON: \(error)")
            }
            guard let ready = document.rows(named: "ready") else {
                throw .configuration("census's readiness holds no ready array")
            }
            self.init()
            for row in ready {
                guard let repository = Swift.String(row["repository"] as JSON?)?.lowercased() else { continue }
                if let head = Swift.String(row["head"] as JSON?) { heads[repository] = head }
                let stated = row["missing"].array
                var lacks = (stated ?? []).compactMap { Swift.String($0 as JSON?) }
                if lacks.isEmpty, stated == nil || Swift.Bool(row["ready"]) == false { lacks = ["not ready"] }
                missing[repository] = lacks
            }
        }

        func missing(_ name: Swift.String, at sha: Swift.String) -> [Swift.String] {
            let repository = "\(Rule.organization)/\(name)".lowercased()
            guard let lacks = missing[repository] else { return ["census: no reading of \(repository)"] }
            guard let head = heads[repository] else { return lacks.map { "census: \($0)" } }
            guard head == sha else { return ["census: it read \(head.prefix(7)), not this commit"] }
            return lacks.map { "census: \($0)" }
        }
    }
#endif
