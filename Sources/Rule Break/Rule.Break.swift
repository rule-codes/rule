#if Command
    package import Git
    package import Rule
    package import Rule_Coverage
    package import Rule_Reason

    extension Rule {
        package struct Break: Sendable, Hashable {
            package let kind: Kind
            package let file: Git::Git.Path
            package let position: Rule.Coverage.Position
            package let last: Swift.Int
            package let change: Swift.String
            package let isPublic: Swift.Bool
            package let place: Rule.Reason.Place
            let span: Swift.Range<Swift.Int>
            let pieces: [Piece]
        }
    }

    extension Rule.Break {
        package func isOn(_ changes: Changes) -> Swift.Bool { changes.holds(file, position.line, through: last) }

        package static func chosen(_ breaks: [Self], in regions: [Rule.Coverage.Region]) -> [Self] {
            let own = Dictionary(grouping: regions, by: \.file)
            let ran = breaks.filter { Rule.Coverage.Region.ran($0.position, in: own[$0.file] ?? []) }
            var chosen: [Self] = []
            for candidate in ran.sorted(by: { ($0.file, $0.position.line, $0.kind, $0.position) < ($1.file, $1.position.line, $1.kind, $1.position) }) {
                if let last = chosen.last, last.file == candidate.file, last.position.line == candidate.position.line { continue }
                chosen.append(candidate)
            }
            return chosen
        }

        package static func refused(_ output: Swift.String, root: Swift.String, breaks: [Swift.Int: Self]) -> Swift.Set<Swift.Int> {
            var refused: Swift.Set<Swift.Int> = []
            for line in Rule.Coverage.State.plain(output).split(separator: "\n") {
                guard let error = line.firstRange(of: ": error: "), let start = line.firstRange(of: root + "/") else { continue }
                guard start.upperBound < error.lowerBound else { continue }
                let place = line[start.upperBound..<error.lowerBound].split(separator: ":")
                guard place.count >= 2, let number = Swift.Int(place[1]) else { continue }
                let before = breaks.filter { $0.value.file.description == place[0] && $0.value.position.line <= number }
                let holding = before.filter { number <= $0.value.last }
                guard let nearest = (holding.isEmpty ? before : holding).max(by: { $0.value.position < $1.value.position }) else { continue }
                refused.insert(nearest.key)
            }
            return refused
        }
    }
#endif
