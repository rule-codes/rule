#if Command
    import Git
    import Rule
    import Rule_Counted

    extension Rule.Application.Allocations {
        struct Tally: Sendable {
            var counted = 0
            var over = 0
            var hand = 0
            var failed: [Swift.String: Swift.Int] = [:]
            var absent = 0
            var written = 0
            var unwritten: [Swift.String] = []
            var compared = 0
            var lacking = 0
            var incomparable = 0
        }
    }

    extension Rule.Application.Allocations.Tally {
        var toolFailed: Swift.Int { failed.values.reduce(0, +) }

        mutating func take(_ original: Rule::Rule.Counted.Original?) {
            switch original {
            case .counted: compared += 1
            case .lacks: lacking += 1
            case .uncounted: incomparable += 1
            case nil: break
            }
        }

        func comparison(_ baseline: Rule::Rule.Counted.Baseline) -> Swift.String {
            let at = baseline.commit.map { " at \($0.description.prefix(12))" } ?? ""
            let why = baseline.unavailable.map { ": \($0)" } ?? ""
            return "a fork: \(compared) calls compared with the original\(at), \(lacking) it lacks and \(incomparable) not counted in it held to zero rule\(why)"
        }

        func verdict(_ settled: Rule.Application.Allocations.Settled) -> Swift.String {
            switch settled {
            case .failed: "notrun"
            case .stopped: "red"
            case .notbuilt: "notbuilt"
            case .ran: unwritten.isEmpty ? "\(Rule::Rule.Counted.State(counted: counted, over: over, failed: toolFailed))" : "red"
            }
        }

        func summary(
            _ settled: Rule.Application.Allocations.Settled,
            package: Swift.String,
            revision: Rule.Application.Allocations.Revision?
        ) -> Swift.String {
            let line: Swift.String
            switch settled {
            case .failed:
                line = "notrun: the scratch package does not build or run; the compiler's messages are above"

            case .stopped(let reason):
                line = "\(verdict(settled)): \(reason)"

            case .notbuilt(let broken, _):
                line = "notbuilt: \(package) depends on \(broken.joined(separator: ", ")), which does not compile"

            case .ran:
                switch verdict(settled) {
                case "green":
                    line = "green: \(counted) calls counted in a release build, every count held; \(hand) public declarations are to count by hand, \(absent) are not on this platform"

                case "empty":
                    line = "empty: no public call of \(package) was counted; \(hand) public declarations are to count by hand, \(absent) are not on this platform"

                case "notrun":
                    let reasons = failed.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
                    line = "notrun: the tool failed on \(toolFailed) public declarations (\(reasons)); \(counted) calls counted, none over"

                default:
                    let lost = unwritten.isEmpty ? "" : ", \(written) with a hand-written call and no count (\(unwritten[0]))"
                    line = "red: \(counted) calls counted, \(over) over, \(hand) public declarations to count by hand, \(toolFailed) the tool failed on\(lost)"
                }
            }
            return revision.map { "\(line); \(package) \($0.text)" } ?? line
        }
    }
#endif
