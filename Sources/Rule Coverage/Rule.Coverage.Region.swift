package import Rule

extension Rule.Coverage {
    package struct Region: Sendable, Hashable {
        package let file: Swift.String
        package let start: Position
        package let end: Position
        package let count: Swift.Int

        package init(file: Swift.String, start: Position, end: Position, count: Swift.Int) {
            self.file = file
            self.start = start
            self.end = end
            self.count = count
        }
    }
}

extension Rule.Coverage.Region {
    package func holds(_ position: Rule.Coverage.Position) -> Swift.Bool { start <= position && position < end }

    package func holds(_ other: Self) -> Swift.Bool {
        file == other.file && start <= other.start && other.end <= end && (start, end) != (other.start, other.end)
    }

    package func text(in source: Swift.String) -> Swift.String {
        let lines = source.split(separator: "\n", omittingEmptySubsequences: false)
        guard start.line >= 1, end.line <= lines.count, start.line <= end.line else { return "" }
        var held = lines[(start.line - 1)...(end.line - 1)].map { Swift.Array($0.utf8) }
        let last = end.line - start.line
        held[last] = Swift.Array(held[last].prefix(end.column - 1))
        held[0] = Swift.Array(held[0].dropFirst(start.column - 1))
        return held.flatMap { Swift.String(decoding: $0, as: Swift.UTF8.self).split(separator: " ") }.joined(separator: " ")
    }

    package static func ran(_ position: Rule.Coverage.Position, in regions: [Self]) -> Swift.Bool {
        let innermost = regions.filter { $0.holds(position) }.max { ($0.start, $1.end) < ($1.start, $0.end) }
        return (innermost?.count ?? 0) > 0
    }

    package static func outermost(_ regions: [Self]) -> [Self] {
        regions.filter { region in !regions.contains { $0.holds(region) } }
    }
}
