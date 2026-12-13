package import JSON
package import Rule

extension Rule.Fork {
    package struct Difference: Swift.Sendable, Swift.Hashable {
        package var kind: Kind?
        package var subject: Swift.String
        package var line: Swift.Int
        package var text: Swift.String

        package init(kind: Kind?, subject: Swift.String = "", line: Swift.Int, text: Swift.String) {
            self.kind = kind
            self.subject = subject
            self.line = line
            self.text = text
        }
    }
}

extension Rule.Fork.Difference {
    package init(item text: Swift.String, line: Swift.Int) {
        self.init(kind: nil, line: line, text: text)
        guard let marker = ["- ", "* "].first(where: { text.hasPrefix($0) }) else { return }
        let body = text.dropFirst(marker.count)
        let word = body.prefix { $0 != " " }
        guard let kind = Kind(rawValue: Swift.String(word)) else { return }
        let rest = body.dropFirst(word.count + 1)
        guard rest.hasPrefix("`") else { return }
        let inside = rest.dropFirst()
        guard let close = inside.firstIndex(of: "`"), close > inside.startIndex else { return }
        self.kind = kind
        self.subject = Swift.String(inside[..<close])
    }

    package func matches(_ gap: Rule.Fork.Oracle.Gap) -> Swift.Bool {
        guard kind == Kind(gap.kind) else { return false }
        switch gap.kind {
        case .target: return gap.symbol == subject
        case .compile: return gap.file == subject || gap.file.hasPrefix("\(subject)/")
        case .test: return gap.symbol == subject || gap.symbol.hasPrefix("\(subject).")
        case .run: return true
        }
    }

    package func matches(_ gap: Rule.Fork.Surface.Gap) -> Swift.Bool {
        kind == Kind(gap.kind) && (gap.symbol == subject || "\(gap.module).\(gap.symbol)" == subject)
    }

    package var message: Swift.String {
        guard let kind else { return "README line \(line): not checked: \(text)" }
        return "README line \(line): the README lists \(kind.rawValue) `\(subject)`, and the tool finds no such gap"
    }

    package func json(of subject: Rule.Fork.Oracle.Subject) -> JSON {
        .object([
            ("repository", .string(subject.repository)),
            ("revision", .string(subject.revision)),
            ("upstream", .string(subject.upstream)),
            ("matches", .string(subject.matches)),
            ("tag", .string(subject.tag)),
            ("kind", .string(kind == nil ? "unchecked" : "listed")),
            ("listed", .string(kind?.rawValue ?? "")),
            ("symbol", .string(self.subject)),
            ("line", .number(line)),
            ("message", .string(message)),
        ])
    }
}
