internal import Rule

extension Rule.Source.Repaired {
    package struct Repair: Sendable, Equatable {
        package let rule: Swift.String
        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository as Git lists it, with / on every platform, printed in the report; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
        package let file: Swift.String
        package let lines: [Swift.Int]

        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository as Git lists it, with / on every platform, printed in the report; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
        package init(rule: Swift.String, file: Swift.String, lines: [Swift.Int]) {
            self.rule = rule
            self.file = file
            self.lines = lines.sorted()
        }
    }
}

extension Rule.Source.Repaired.Repair {
    package static func lines(before: [Swift.UInt8]?, after: [Swift.UInt8]?) -> [Swift.Int] {
        guard let before else { return [] }
        let old = Self.split(before)
        guard let after else { return old.indices.map { $0 + 1 } }
        let new = Self.split(after)
        var head = 0
        while head < old.count, head < new.count, old[head] == new[head] { head += 1 }
        var oldEnd = old.endIndex
        var newEnd = new.endIndex
        while oldEnd > head, newEnd > head, old[oldEnd - 1] == new[newEnd - 1] {
            oldEnd -= 1
            newEnd -= 1
        }
        let a = old[head..<oldEnd]
        let b = new[head..<newEnd]
        guard !a.isEmpty else { return [] }
        guard !b.isEmpty else { return Swift.Array((head + 1)...(head + a.count)) }
        let rows = a.count + 1
        let columns = b.count + 1
        var table = [Swift.Int](repeating: 0, count: rows * columns)
        for i in (0..<a.count).reversed() {
            for j in (0..<b.count).reversed() {
                table[i * columns + j] =
                    a[a.startIndex + i] == b[b.startIndex + j]
                    ? table[(i + 1) * columns + j + 1] + 1
                    : max(table[(i + 1) * columns + j], table[i * columns + j + 1])
            }
        }
        var touched: [Swift.Int] = []
        var i = 0
        var j = 0
        while i < a.count {
            if j < b.count, a[a.startIndex + i] == b[b.startIndex + j] {
                i += 1
                j += 1
            } else if j < b.count, table[i * columns + j + 1] >= table[(i + 1) * columns + j] {
                j += 1
            } else {
                touched.append(head + i + 1)
                i += 1
            }
        }
        return touched
    }

    package var spans: Swift.String {
        var parts: [Swift.String] = []
        var index = lines.startIndex
        while index < lines.endIndex {
            var end = index
            while end + 1 < lines.endIndex, lines[end + 1] == lines[end] + 1 { end += 1 }
            parts.append(end == index ? "\(lines[index])" : "\(lines[index])-\(lines[end])")
            index = end + 1
        }
        return parts.joined(separator: ", ")
    }

    private static func split(_ bytes: [Swift.UInt8]) -> [Swift.ArraySlice<Swift.UInt8>] {
        guard !bytes.isEmpty else { return [] }
        var lines = bytes.split(separator: 0x0A, omittingEmptySubsequences: false)
        if bytes.last == 0x0A { lines.removeLast() }
        return lines
    }
}
