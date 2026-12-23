#if Command
    package import Rule

    extension Rule.Compare {
        package struct Declaration: Sendable, Hashable {
            package let owner: [Swift.String]
            package let name: Swift.String
            package let labels: [Swift.String]
            package let types: [Swift.String]
            package let result: Swift.String
            package let kind: Kind
            package let line: Swift.Int
            package let length: Swift.Int
            package let references: References

            package init(
                owner: [Swift.String],
                name: Swift.String,
                labels: [Swift.String],
                types: [Swift.String] = [],
                result: Swift.String = "",
                kind: Kind = .function,
                line: Swift.Int = 1,
                length: Swift.Int = 0,
                references: References = .init()
            ) {
                self.owner = owner
                self.name = name
                self.labels = labels
                self.types = types
                self.result = result
                self.kind = kind
                self.line = line
                self.length = length
                self.references = references
            }
        }
    }

    extension Rule.Compare.Declaration {
        package static var body: Swift.Int { 3 }

        package var key: Swift.String {
            (owner + [name]).joined(separator: ".") + "(" + labels.joined(separator: ":") + ")" + types.joined(separator: ",")
        }

        package var signature: Swift.String {
            guard kind != .property else { return name }
            return name + "(" + labels.map { $0 + ":" }.joined() + ")"
        }

        package var words: [Swift.String] {
            let parts: [Swift.String] =
                switch kind {
                case .initializer: [owner.last ?? ""] + labels
                case .function, .property: [name]
                }
            var seen: Swift.Set<Swift.String> = []
            return parts.flatMap(Self.split).filter { $0.count > 1 && !Self.empty.contains($0) && seen.insert($0).inserted }
        }

        static let empty: Swift.Set<Swift.String> = [
            "an", "and", "as", "at", "by", "for", "from", "in", "init", "into", "is", "of", "on", "the", "to", "using", "with",
        ]

        package static func split(_ name: Swift.String) -> [Swift.String] {
            var words: [Swift.String] = []
            var word = ""
            let characters = Swift.Array(name)
            for (index, character) in characters.enumerated() {
                guard character.isLetter || character.isNumber else {
                    words.append(word)
                    word = ""
                    continue
                }
                if character.isUppercase, !word.isEmpty {
                    let after = index + 1 < characters.count && characters[index + 1].isLowercase
                    if word.last?.isUppercase != true || after {
                        words.append(word)
                        word = ""
                    }
                }
                word.append(character)
            }
            words.append(word)
            return words.filter { !$0.isEmpty }.map { $0.lowercased() }
        }
    }
#endif
