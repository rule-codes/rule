#if Command
    internal import Rule

    extension Rule.Break {
        package struct Reasons: Sendable, Hashable {
            package var given: [Swift.String: Swift.String]
        }
    }

    extension Rule.Break.Reasons {
        package static let file = "Tests/Break Reasons.tsv"

        package init(_ text: Swift.String) {
            var given: [Swift.String: Swift.String] = [:]
            for line in text.split(separator: "\n") {
                let parts = line.split(separator: "\t", maxSplits: 1)
                guard parts.count == 2, !line.hasPrefix("#") else { continue }
                given[Swift.String(parts[0])] = Swift.String(parts[1])
            }
            self.init(given: given)
        }
    }
#endif
