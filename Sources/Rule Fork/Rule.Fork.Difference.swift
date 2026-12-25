#if Command
    import Git
    package import JSON
    import Path
    package import Rule

    extension Rule.Fork {
        package struct Difference: Swift.Sendable, Swift.Hashable {
            package var kind: Kind?
            package var subject: Swift.String
            package var line: Swift.Int
            package var text: Swift.String
            package var platform: Platform?

            package init(kind: Kind?, subject: Swift.String = "", line: Swift.Int, text: Swift.String, platform: Platform? = nil) {
                self.kind = kind
                self.subject = subject
                self.line = line
                self.text = text
                self.platform = platform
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
            let after = inside[inside.index(after: close)...]
            if after.hasPrefix(" on ") {
                self.platform = Platform(rawValue: Swift.String(after.dropFirst(4).prefix { $0.isLetter }))
            }
        }

        package func holds(on platform: Platform) -> Swift.Bool {
            self.platform == nil || self.platform == platform
        }

        package static func subjects(of gap: Rule.Fork.Oracle.Gap) -> [Swift.String]? {
            switch gap.kind {
            case .target: [gap.symbol]
            case .compile: [gap.file?.string ?? ""] + heads(of: gap.file?.string ?? "", before: "/")
            case .test: [gap.symbol] + heads(of: gap.symbol, before: ".")
            case .run: nil
            }
        }

        package static func subjects(of gap: Rule.Fork.Surface.Gap) -> [Swift.String]? {
            [gap.symbol, "\(gap.module).\(gap.symbol)", "\(gap.module).*"]
        }

        private static func heads(of text: Swift.String, before separator: Swift.Character) -> [Swift.String] {
            text.indices.compactMap { text[$0] == separator ? Swift.String(text[..<$0]) : nil }
        }

        package var message: Swift.String {
            guard let kind else { return "README line \(line): not checked: \(text)" }
            var place = ""
            if let platform { place = " on \(platform.rawValue)" }
            return "README line \(line): the README lists \(kind.rawValue) `\(subject)`\(place), and the tool finds no such gap"
        }

        package func json(of subject: Rule.Fork.Oracle.Subject) -> JSON {
            .object([
                ("repository", .string(subject.repository.description)),
                ("revision", .string(subject.revision.description)),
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
#endif
