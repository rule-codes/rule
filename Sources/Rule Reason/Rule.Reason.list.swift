#if Command
    internal import JSON
    package import Rule

    extension Rule.Reason {
        package static func list(parsing text: Swift.String) throws(Rule.Error) -> [Self] {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(text)
            } catch {
                throw .configuration("the reasons are no JSON: \(error)")
            }
            guard let entries = document.array else { throw .configuration("the reasons are no JSON array") }
            var reasons: [Self] = []
            for entry in entries {
                guard let name = Swift.String(entry["place"] as JSON?), let digest = Swift.String(entry["digest"] as JSON?),
                    let claim = Swift.String(entry["claim"] as JSON?).flatMap(Claim.init(rawValue:)),
                    let text = Swift.String(entry["reason"] as JSON?), text.contains(where: { !$0.isWhitespace }),
                    let writer = job(entry["writer"])
                else { throw .configuration("a reason needs place, digest, claim, reason and writer, a job's number: \(entry.serialize())") }
                let reader = job(entry["reader"])
                guard reader != nil || (entry.object ?? []).allSatisfy({ $0.key != "reader" }) else {
                    throw .configuration("the reader of a reason is a job's number: \(entry.serialize())")
                }
                reasons.append(.init(place: .init(name: name, digest: .init(digest)), claim: claim, text: text, writer: writer, reader: reader))
            }
            return reasons
        }

        private static func job(_ value: JSON) -> Job? {
            value.isNumber ? Swift.Int(value.serialize()).flatMap(Job.init) : nil
        }
    }
#endif
