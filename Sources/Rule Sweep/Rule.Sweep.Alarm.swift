#if Command
    package import JSON
    internal import Rule

    extension Rule.Sweep {
        package struct Alarm: Swift.Sendable, Swift.Equatable {
            package let check: Swift.String
            package let run: Swift.String
            package let now: Swift.String
            package let machine: Swift.Bool

            package init(check: Swift.String, run: Swift.String, now: Swift.String, machine: Swift.Bool = false) {
                self.check = check
                self.run = run
                self.now = now
                self.machine = machine
            }
        }
    }

    extension Rule.Sweep.Alarm {
        static let since = "Not measured since: "

        package var title: Swift.String {
            machine ? "The machine or the network fails the \(check) check of the sweep" : "The \(check) check of the sweep does not measure"
        }

        package func open(issues: JSON) -> (number: Swift.Int, body: Swift.String)? {
            for issue in issues.array ?? [] where Swift.String(issue["title"]) == title {
                if let number = Swift.Int(issue["number"]) { return (number, Swift.String(issue["body"])) }
            }
            return nil
        }

        package func body(reason: Swift.String, earlier: Swift.String?) -> Swift.String {
            let first = earlier?.split(whereSeparator: \.isNewline).first { $0.hasPrefix(Self.since) }.map { Swift.String($0.dropFirst(Self.since.count)) }
            let found =
                machine
                ? "The machine or the network failed three times in a row while the \(check) check of the sweep measured a package. That says nothing of the package, which stays owed, until a run in which this does not happen closes this issue."
                : "The \(check) check of the sweep has not measured. Its results do not count and its work stays owed, until a run measures again and closes this issue."
            return """
                \(found)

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
