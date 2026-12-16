import Rule

extension Rule.Sweep.Expectations {
    enum Name {}
}

extension Rule.Sweep.Expectations.Name {
    static func test(at number: Swift.Int, kind: Rule.Sweep.Expectations.Kind, in text: Swift.String) -> Swift.String {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(Swift.String.init)
        guard number >= 1, number <= lines.count else { return "" }
        let index = number - 1
        switch kind {
        case .suite:
            for line in lines[index..<Swift.min(lines.count, index + 6)] {
                for keyword in ["struct ", "class ", "enum ", "actor ", "extension "] {
                    if let name = declared(after: keyword, in: line) { return name }
                }
            }
            return ""

        case .test:
            for line in lines[index..<Swift.min(lines.count, index + 6)] {
                if let name = declared(after: "func ", in: line) { return name }
            }
            return ""

        default:
            for line in lines[...index].reversed() {
                if let name = declared(after: "func ", in: line) { return name }
            }
            return ""
        }
    }

    static func reference(_ path: Swift.String) -> Swift.String {
        let last = path.split(separator: "/").last.map(Swift.String.init) ?? path
        return Swift.String(last.prefix { $0 != "." })
    }

    static func candidates(file: Swift.String, test: Swift.String) -> [Swift.String] {
        let last = file.split(separator: "/").last.map(Swift.String.init) ?? file
        var names = [last]
        if let dot = last.lastIndex(of: "."), dot != last.startIndex { names.append(Swift.String(last[..<dot])) }
        if !test.isEmpty { names.append(test) }
        return names
    }

    static func declared(after keyword: Swift.String, in line: Swift.String) -> Swift.String? {
        guard let range = line.firstRange(of: keyword) else { return nil }
        if range.lowerBound != line.startIndex {
            let before = line[line.index(before: range.lowerBound)]
            guard before == " " || before == "\t" else { return nil }
        }
        let rest = line[range.upperBound...].drop { $0 == " " }
        if rest.first == "`" {
            let inner = rest.dropFirst().prefix { $0 != "`" }
            return inner.isEmpty ? nil : Swift.String(inner)
        }
        let name = rest.prefix { $0.isLetter || $0.isNumber || $0 == "_" }
        return name.isEmpty ? nil : Swift.String(name)
    }
}
