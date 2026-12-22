package import JSON
package import Rule

extension Rule.Fork.Eval {
    package struct Measure: Swift.Sendable, Swift.Hashable {
        package var name: Swift.String
        package var unit: Swift.String
        package var value: Swift.Int

        package init(name: Swift.String, unit: Swift.String, value: Swift.Int) {
            self.name = name
            self.unit = unit
            self.value = value
        }
    }
}

extension Rule.Fork.Eval.Measure {
    package var json: JSON {
        .object([("name", .string(name)), ("unit", .string(unit)), ("value", .number(value))])
    }

    package static func all(in output: Swift.String) -> [Rule.Fork.Eval.Measure] {
        output.split(separator: "\n").compactMap { line in
            guard line.hasPrefix("{") else { return nil }
            let parsed: JSON
            do { parsed = try JSON.parse(Swift.String(line)) } catch { return nil }
            let name = Swift.String(parsed["name"])
            let unit = Swift.String(parsed["unit"])
            guard !name.isEmpty, !unit.isEmpty, let value = Swift.Int(parsed["value"]) else { return nil }
            return .init(name: name, unit: unit, value: value)
        }
    }
}
