#if Command
    package import JSON
    internal import Rule

    extension Rule.Sweep {
        package struct Alarm: Swift.Sendable, Swift.Equatable {
            package let check: Swift.String
            package let run: Swift.String
            package let now: Swift.String

            package init(check: Swift.String, run: Swift.String, now: Swift.String) {
                self.check = check
                self.run = run
                self.now = now
            }
        }
    }

    extension Rule.Sweep.Alarm {
        static let since = "Not measured since: "

        package var title: Swift.String {
            "The \(check) check of the sweep does not measure"
        }

        package func open(issues: JSON) -> (number: Swift.Int, body: Swift.String)? {
            for issue in issues.array ?? [] where Swift.String(issue["title"]) == title {
                if let number = Swift.Int(issue["number"]) { return (number, Swift.String(issue["body"])) }
            }
            return nil
        }

        package func body(reason: Swift.String, earlier: Swift.String?) -> Swift.String {
            let first = earlier?.split(whereSeparator: \.isNewline).first { $0.hasPrefix(Self.since) }.map { Swift.String($0.dropFirst(Self.since.count)) }
            return """
                The \(check) check of the sweep has not measured. Its results do not count and its work stays owed, until a run measures again and closes this issue.

                \(Self.since)\(first ?? now)

                Last run that did not measure: \(run)

                Reason: \(reason)

                """
        }

        package var measured: Swift.String {
            "This run measured again: \(run)"
        }
    }
#endif
