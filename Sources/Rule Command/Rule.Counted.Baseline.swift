#if Command
    import Git
    import JSON
    import Rule
    import Rule_Counted

    extension Rule::Rule.Counted.Baseline {
        var kept: Swift.String {
            let order = { (lhs: Call, rhs: Call) in (lhs.target, lhs.call) < (rhs.target, rhs.call) }
            let counted: [JSON] = counts.keys.sorted(by: order).map {
                .object([("target", .string($0.target)), ("call", .string($0.call)), ("count", .number(counts[$0] ?? 0))])
            }
            let uncounted: [JSON] = reasons.keys.sorted(by: order).map {
                .object([("target", .string($0.target)), ("call", .string($0.call)), ("reason", .string(reasons[$0] ?? ""))])
            }
            return JSON.object([("counted", .array(counted)), ("uncounted", .array(uncounted))]).serialize()
        }

        init?(kept text: Swift.String, commit: Git::Git.Object.ID?) {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(text)
            } catch {
                return nil
            }
            guard let counted = document["counted"].array, let uncounted = document["uncounted"].array else { return nil }
            self.init(commit: commit)
            for row in counted {
                guard let target = Swift.String(row["target"] as JSON?), let call = Swift.String(row["call"] as JSON?),
                    let count = Swift.Int(row["count"])
                else { return nil }
                counts[.init(target: target, call: call)] = count
            }
            for row in uncounted {
                guard let target = Swift.String(row["target"] as JSON?), let call = Swift.String(row["call"] as JSON?),
                    let reason = Swift.String(row["reason"] as JSON?)
                else { return nil }
                reasons[.init(target: target, call: call)] = reason
            }
        }
    }
#endif
