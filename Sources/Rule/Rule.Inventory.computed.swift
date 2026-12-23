internal import JSON

extension Rule.Inventory {
    public static func computed(_ placement: [Swift.UInt8], by catalogue: [Swift.UInt8]) throws(Rule.Error) -> Swift.String {
        let document = try parsed(placement, as: "rule.codes' inventory")
        let listed = try parsed(catalogue, as: "census's catalogue")
        guard let entries = listed["entries"].array else {
            throw .configuration("census's catalogue holds no entries array")
        }
        var classes: [Swift.String: Swift.String] = [:]
        for entry in entries {
            guard let repository = Swift.String(entry["repository"] as JSON?), let found = Swift.String(entry["computed"] as JSON?)
            else { continue }
            classes[repository.lowercased()] = found
        }
        guard let rows = document["placement"].array, let members = document.object else {
            throw .configuration("rule.codes' inventory holds no placement array")
        }
        let classed = rows.map { row -> JSON in
            let stated = Swift.String(row["class"] as JSON?)
            guard stated == nil || Rule.Kind.computes(stated),
                let fields = row.object,
                let repository = Swift.String(row["repository"] as JSON?)
            else { return row }
            var kept = fields.map { ($0.key, $0.value) }.filter { $0.0 != "class" }
            if let found = classes[repository.lowercased()] { kept.append(("class", .string(found))) }
            return .object(kept)
        }
        return JSON.object(
            members.map { ($0.key, $0.key == "placement" ? .array(classed) : $0.value) }
        ).serialize()
    }

    private static func parsed(_ bytes: [Swift.UInt8], as subject: Swift.String) throws(Rule.Error) -> JSON {
        do throws(JSON.Error) {
            return try JSON.parse(Swift.String(decoding: bytes, as: Swift.UTF8.self))
        } catch {
            throw .configuration("\(subject) is not JSON: \(error)")
        }
    }
}
