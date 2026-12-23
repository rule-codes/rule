#if Command
    package import JSON
    internal import Rule

    extension Rule.Sweep {
        package struct Owed: Swift.Sendable, Swift.Equatable {
            package let names: [Swift.String]

            package init(record: JSON) {
                let signs = ["time ran out", "deadline came", "part's deadline", "ended before", "ended without a result", "did not end"]
                self.names = (record["results"].array ?? []).compactMap { result in
                    let detail = Swift.String(result["detail"])
                    guard Swift.String(result["state"]) == "notrun", signs.contains(where: { detail.contains($0) }) else { return nil }
                    return Swift.String(result["name"])
                }
            }
        }
    }
#endif
