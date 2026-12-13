package import Rule

extension Rule.Readme {
    package struct Metadata: Sendable, Hashable {
        package let values: [Swift.String: Swift.String]

        package init(values: [Swift.String: Swift.String]) {
            self.values = values
        }
    }
}

extension Rule.Readme.Metadata {
    // swift-linter:disable:next raw concept
    // REASON: a path inside a repository, written with / on every platform; looked at File.Path.
    package static let path: Swift.String = ".github/metadata.yaml"

    package init(yaml text: Swift.String) {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map { $0.filter { $0 != "\r" } }
        var values: [Swift.String: Swift.String] = [:]
        var index = 0
        while index < lines.count {
            let line = lines[index]
            index += 1
            guard let first = line.first, first != " ", first != "#", first != "-", let colon = line.firstIndex(of: ":")
            else { continue }
            let key = Self.trimmed(line[..<colon])
            let rest = Swift.String(line[line.index(after: colon)...].drop { $0 == " " })
            if rest.hasPrefix(">") || rest.hasPrefix("|") {
                var block: [Swift.Substring] = []
                while index < lines.count, lines[index].first == " " || lines[index].isEmpty {
                    block.append(lines[index].drop { $0 == " " })
                    index += 1
                }
                while block.last?.isEmpty == true { block.removeLast() }
                values[key] = block.joined(separator: rest.hasPrefix(">") ? " " : "\n")
            } else {
                values[key] = Self.scalar(rest)
            }
        }
        self.init(values: values)
    }

    package var description: Swift.String? { values["description"].flatMap { $0.isEmpty ? nil : $0 } }

    package var kind: Swift.String? { values["class"].flatMap { $0.isEmpty ? nil : $0 } }

    // swift-linter:disable:next raw concept
    // REASON: the owner/name an inventory row holds as text, as Rule.Inventory.Row does; looked at GitHub.Repository.Slug.
    package func row(repository: Swift.String, manifest: Rule.Readme.Manifest) -> Rule.Inventory.Row {
        Rule.Inventory.Row(
            repository: repository,
            owner: repository.split(separator: "/").first.map(Swift.String.init) ?? "",
            visibility: values["visibility"] ?? "private",
            kind: kind,
            description: description,
            platforms: manifest.platforms
        )
    }

    static func scalar(_ text: Swift.String) -> Swift.String {
        if text.hasPrefix("'") {
            var value = ""
            var rest = Swift.Substring(text.dropFirst())
            while let character = rest.first {
                rest = rest.dropFirst()
                guard character == "'" else {
                    value.append(character)
                    continue
                }
                guard rest.first == "'" else { break }
                value.append("'")
                rest = rest.dropFirst()
            }
            return value
        }
        if text.hasPrefix("\"") {
            var value = ""
            var rest = Swift.Substring(text.dropFirst())
            while let character = rest.first {
                rest = rest.dropFirst()
                if character == "\"" { break }
                guard character == "\\", let escaped = rest.first else {
                    value.append(character)
                    continue
                }
                rest = rest.dropFirst()
                value.append(escaped == "n" ? "\n" : escaped == "t" ? "\t" : escaped)
            }
            return value
        }
        var plain = Swift.Substring(text)
        var previous: Swift.Character = " "
        for index in text.indices {
            if text[index] == "#", previous == " " {
                plain = text[..<index]
                break
            }
            previous = text[index]
        }
        return trimmed(plain)
    }

    static func trimmed(_ text: Swift.Substring) -> Swift.String {
        var end = text.endIndex
        while end > text.startIndex, text[text.index(before: end)] == " " { end = text.index(before: end) }
        return Swift.String(text[..<end])
    }
}
