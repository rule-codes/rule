#if Command
    internal import JSON
    internal import Product_Macro
    package import Rule

    extension Rule.Waiver {
        @Memberwise
        package struct Reason: Sendable, Hashable {
            package let key: Swift.String
            package let safety: Safety
            package let note: Swift.String
        }
    }

    extension Rule.Waiver.Reason {
        package static func list(parsing text: Swift.String) throws(Rule.Error) -> [Self] {
            let document: JSON
            do {
                document = try JSON.parse(text)
            } catch {
                throw .configuration("the reasons are no JSON: \(error)")
            }
            guard let entries = document.array else { throw .configuration("the reasons are no JSON array") }
            var reasons: [Self] = []
            for entry in entries {
                guard let key = Swift.String(entry["key"] as JSON?),
                    let safety = Swift.String(entry["safety"] as JSON?).flatMap(Rule.Waiver.Safety.init(rawValue:)),
                    let note = Swift.String(entry["note"] as JSON?), !note.isEmpty
                else { throw .configuration("a reason needs key, safety and note: \(entry.serialize())") }
                reasons.append(.init(key: key, safety: safety, note: note))
            }
            return reasons
        }
    }
#endif
