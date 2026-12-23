#if Command
    import Rule

    extension Rule.Application.Tag {
        struct Row: Swift.Sendable, Swift.Equatable {
            var pin: Pin
            var reasons: [Swift.String]
            var open: [Swift.String]
            var waits: [Swift.String]

            init(pin: Pin, reasons: [Swift.String] = [], open: [Swift.String] = [], waits: [Swift.String] = []) {
                self.pin = pin
                self.reasons = reasons
                self.open = open
                self.waits = waits
            }
        }
    }

    extension Rule.Application.Tag.Row {
        var closed: Swift.Bool { pin.role == .row && open.isEmpty }

        var may: Swift.Bool { closed && waits.isEmpty && reasons.isEmpty }

        func line(_ version: Swift.String) -> Swift.String {
            let failing = reasons.isEmpty ? "" : ", and it fails: " + reasons.joined(separator: "; ")
            let verdict: Swift.String
            switch pin.role {
            case .released:
                verdict = "has the tag \(version)" + failing

            case .outside:
                verdict = "has no tag \(version) and is not in the set" + failing

            case .row:
                var parts: [Swift.String] = []
                if !open.isEmpty { parts.append("it takes \(open.joined(separator: ", ")), not tagged \(version) and not closed") }
                if !waits.isEmpty { parts.append("it takes \(waits.joined(separator: ", ")), not to be tagged in this run") }
                parts += reasons
                verdict = (closed ? "closed" : "open") + (may ? ", may be tagged" : ", may not be tagged: " + parts.joined(separator: "; "))
            }
            return "\(pin.name) \(pin.sha) \(verdict)"
        }
    }
#endif
