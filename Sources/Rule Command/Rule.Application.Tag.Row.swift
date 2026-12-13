import Rule

extension Rule.Application.Tag {
    struct Row: Swift.Sendable, Swift.Equatable {
        var pin: Pin
        var reasons: [Swift.String]

        init(pin: Pin, reasons: [Swift.String] = []) {
            self.pin = pin
            self.reasons = reasons
        }
    }
}

extension Rule.Application.Tag.Row {
    var may: Swift.Bool { pin.tagged && reasons.isEmpty }

    var line: Swift.String {
        let verdict: Swift.String =
            if !pin.tagged {
                reasons.isEmpty ? "pinned, not in the set" : "pinned, not in the set, and it fails: " + reasons.joined(separator: "; ")
            } else if reasons.isEmpty {
                "may be tagged"
            } else {
                "may not be tagged: " + reasons.joined(separator: "; ")
            }
        return "\(pin.name) \(pin.sha) \(verdict)"
    }
}
