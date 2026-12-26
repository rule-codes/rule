#if Command
    package import Rule

    extension Rule.Fork.Input {
        package struct Answers: Swift.Sendable, Swift.Hashable {
            package var cases: [Swift.Int: [Answer]] = [:]
            package var inputs: [Swift.Int: Swift.String] = [:]

            package init() {}
        }
    }

    extension Rule.Fork.Input.Answers {
        package typealias Place = (number: Swift.Int, operation: Swift.Int)

        package mutating func take(_ output: Swift.String) -> Swift.Bool {
            for line in output.split(separator: "\n") {
                if line == "end" { return true }
                let parts = line.split(separator: "\t", omittingEmptySubsequences: false).map(Swift.String.init)
                guard parts.count == 4, let number = Swift.Int(parts[0]) else { continue }
                if parts[1] == "input" {
                    inputs[number] = parts[2]
                } else if let kind = Rule.Fork.Input.Answer.Kind(rawValue: parts[1]) {
                    cases[number, default: []].append(.init(kind: kind, text: parts[2], message: parts[3]))
                }
            }
            return false
        }

        package mutating func end(at place: Place, of operations: Swift.Int, _ reason: Swift.String) -> Place {
            cases[place.number, default: []].append(.init(kind: .ends, message: reason))
            return self.place(after: place.number, of: operations)
        }

        package func place(after number: Swift.Int, of operations: Swift.Int) -> Place {
            let done = cases[number]?.count ?? 0
            return done < operations ? (number, done) : (number + 1, 0)
        }

        package func progress(of count: Swift.Int) -> Swift.String {
            let ends = Swift.Dictionary(grouping: cases.values.joined().filter { $0.kind == .ends }, by: \.message)
            let codes = ends.sorted { $0.key < $1.key }.map { "\($0.value.count) with exit code \($0.key)" }
            return "\(cases.count) of \(count) inputs answered, " + (codes.isEmpty ? "no end of the process" : "ends of the process: \(codes.joined(separator: ", "))")
        }

        package func differing(from other: Self) -> [Swift.Int] {
            cases.keys.filter { cases[$0] != other.cases[$0] }.sorted()
        }

        package func whole(_ number: Swift.Int, from kept: Self) -> [Rule.Fork.Input.Answer] {
            var texts = (kept.cases[number] ?? [])[...]
            return (cases[number] ?? []).map { $0.kind == .ends ? $0 : texts.popFirst() ?? $0 }
        }

        package func refused(beside other: Self, on number: Swift.Int, isLast: Swift.Bool = false) -> Swift.Set<Swift.String>? {
            let (ours, theirs) = (cases[number] ?? [], other.cases[number] ?? [])
            guard ours.count == theirs.count else { return nil }
            var named: Swift.Set<Swift.String> = []
            for (our, their) in zip(ours, theirs) where our != their {
                if our.isReworded(from: their) {
                    named.insert(Rule.Fork.Input.message)
                } else if isLast, our.isRefused(after: their) {
                    named.insert(Rule.Fork.Input.before)
                } else {
                    return nil
                }
            }
            return named
        }
    }
#endif
