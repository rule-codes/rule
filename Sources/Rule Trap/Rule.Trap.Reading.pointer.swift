#if Command
    internal import Rule

    extension Rule.Trap.Reading {
        private static func pointer(_ type: Swift.String) -> Swift.Bool {
            ["$sSp", "$sSP", "$sSV", "$sSv"].contains { type.hasPrefix($0) }
        }

        mutating func pointer(
            _ node: Rule.Trap.Node,
            _ name: Swift.String,
            _ arguments: [Rule.Trap.Node],
            _ labels: [Swift.String],
            _ values: [Rule.Trap.Interval?],
            _ receiver: Rule.Trap.Node?,
            _ facts: Rule.Trap.Facts
        ) -> Rule.Trap.Interval?? {
            if ["seconds", "milliseconds", "microseconds", "nanoseconds"].contains(name), node.type == "$ss8DurationVD", arguments.count == 1 {
                return scaled(node, name, arguments[0], facts)
            }
            if name == "unsafeBitCast", arguments.count == 2 {
                let words: Swift.Set<Swift.String> = ["$sSuD", "$sSiD", "$sScJD"]
                let target = arguments[1].type.hasSuffix("mD") ? "\(arguments[1].type.dropLast(2))D" : ""
                return words.contains(arguments[0].type) && words.contains(target) ? .some(nil) : nil
            }
            if name == "index", labels == ["after"] || labels == ["before"], receiver.map({ $0.type.hasPrefix("$sSay") }) == true, let first = values.first ?? nil,
                let whole = Rule.Trap.Interval.of(type: "$sSiD")
            {
                let after = labels == ["after"]
                if after ? first.high < whole.high : first.low > whole.low { return .some(nil) }
                let reach = reach(arguments[0], facts)
                let shown = after ? reach?.high == whole.high : reach?.low == whole.low
                add(.arithmetic, node, "the result may not fit", shown: shown ? reach?.roots : nil)
                return .some(nil)
            }
            if name == "append", let receiver, ["$ss10OutputSpanV", "$ss13OutputRawSpanV"].contains(where: { receiver.type.hasPrefix($0) }) {
                if let span = key(receiver, facts), (facts.ranges["\(span).freeCapacity"]?.low ?? 0) >= 1, labels == [""] { return .some(nil) }
                add(.precondition, node, "the span may be full", shown: open(receiver, facts))
                return .some(nil)
            }
            if name == "allocate", labels == ["capacity"], let count = values.first ?? nil {
                if count.low >= 0, count.high <= Rule.Trap.Reach.many { return .some(nil) }
                add(.precondition, node, "the count may be negative or too large", shown: outside(arguments[0], facts))
                return .some(nil)
            }
            guard let receiver, Self.pointer(receiver.type) else { return nil }
            if ["successor", "predecessor", "move", "storeBytes", "advanced"].contains(name), name != "storeBytes" { return .some(nil) }
            if name == "initialize", labels == ["to"] { return .some(nil) }
            guard let place = labels.firstIndex(of: "count"), place < values.count else { return nil }
            let counted = (name == "initialize" || name == "update") && labels == ["repeating", "count"] || name == "deinitialize" || name == "moveInitialize"
            if (values[place]?.low ?? -1) < 0 {
                add(.precondition, node, "the count may be negative", shown: negative(arguments[place], facts))
                return .some(nil)
            }
            if counted { return .some(nil) }
            guard ["initialize", "update", "moveUpdate"].contains(name), labels.first == "from" else { return nil }
            add(.precondition, node, "the memory may overlap", shown: opened([receiver, arguments[0]], facts))
            return .some(nil)
        }

        private mutating func scaled(
            _ node: Rule.Trap.Node,
            _ name: Swift.String,
            _ argument: Rule.Trap.Node,
            _ facts: Rule.Trap.Facts
        ) -> Rule.Trap.Interval?? {
            let scales: [Swift.String: Swift.Int128] = [
                "seconds": 1_000_000_000_000_000_000, "milliseconds": 1_000_000_000_000_000, "microseconds": 1_000_000_000_000, "nanoseconds": 1_000_000_000,
            ]
            guard Rule.Trap.Interval.of(type: argument.type) != nil else {
                add(.conversion, node, "the number may not fit, or be no number", shown: number(argument, facts))
                return .some(nil)
            }
            guard let value = interval(argument, facts), let scale = scales[name], let range = value.applying("*", .exactly(scale)) else {
                add(.arithmetic, node, "the result may not fit", shown: reach(argument, facts).flatMap { $0.high == .max || $0.low == .min ? $0.roots : nil })
                return .some(nil)
            }
            return .some(range)
        }
    }
#endif
