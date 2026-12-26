#if Command
    package import JSON
    package import Rule
    package import Rule_Composition

    extension Rule.Sweep {
        package struct Notrun: Swift.Sendable, Swift.Equatable {
            package let causes: [Swift.String: [Swift.String]]

            package init(results: [JSON]) {
                let idle = results.filter { Swift.String($0["state"]) == "notrun" }
                self.causes = Swift.Dictionary(grouping: idle) { Self.cause(Swift.String($0["detail"])) }
                    .mapValues { $0.map { Swift.String($0["name"]) }.sorted() }
            }
        }
    }

    extension Rule.Sweep.Notrun {
        package static func cause(_ detail: Swift.String) -> Swift.String {
            var text = detail.prefix { $0 != ":" }
            for mark in [" (round", "; "] {
                if let range = text.firstRange(of: mark) { text = text[..<range.lowerBound] }
            }
            return Swift.String(text)
        }

        package static func lost(by plan: Rule.Composition.Plan, results: [JSON]) -> [JSON] {
            let given = Swift.Set(results.map { Swift.String($0["name"]) })
            return plan.parts.flatMap { part in
                part.tested.filter { !given.contains($0) }.map { name in
                    .object([
                        ("name", .string(name)), ("state", .string("notrun")), ("part", .string(part.id)),
                        ("detail", .string("its part (\(part.id)) ended without a result")),
                    ])
                }
            }
        }

        package func summary(of check: Swift.String, among count: Swift.Int) -> Swift.String {
            let total = causes.values.reduce(0) { $0 + $1.count }
            guard total > 0 else { return "Every one of the \(count) packages of the \(check) sweep ran.\n" }
            let lines = causes.sorted { ($1.value.count, $0.key) < ($0.value.count, $1.key) }.map { cause, names in
                "| \(names.count) | \(cause.replacing("|", with: "\\|")) | \(names.prefix(10).joined(separator: ", "))\(names.count > 10 ? ", …" : "") |\n"
            }
            return "\(total) of the \(count) packages of the \(check) sweep did not run.\n\n| packages | cause | which |\n|---:|---|---|\n" + lines.joined()
        }
    }
#endif
