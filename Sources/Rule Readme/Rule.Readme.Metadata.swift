#if Command
    package import Git
    import Product_Macro
    package import Rule

    extension Rule.Readme {
        @Memberwise
        package struct Metadata: Sendable, Hashable {
            package let values: [Swift.String: Swift.String]
        }
    }

    extension Rule.Readme.Metadata {
        package static let path: Git.Path = ".github/metadata.yaml"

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

        package func row(repository: Rule.Repository.Slug, manifest: Rule.Readme.Manifest) -> Rule.Inventory.Row {
            Rule.Inventory.Row(
                repository: repository,
                owner: repository.owner,
                visibility: values["visibility"] ?? "private",
                kind: kind,
                description: description,
                platforms: manifest.platforms,
                vendor: values["vendor"].flatMap { $0.isEmpty ? nil : $0 },
                clash: values["clash"].flatMap { $0.isEmpty ? nil : $0 }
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
#endif
