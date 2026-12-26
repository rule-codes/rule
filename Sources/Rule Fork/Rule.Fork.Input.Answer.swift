#if Command
    package import Rule

    extension Rule.Fork.Input {
        package struct Answer: Swift.Sendable, Swift.Hashable {
            package var kind: Kind
            package var text: Swift.String
            package var message: Swift.String

            package init(kind: Kind, text: Swift.String = "", message: Swift.String = "") {
                self.kind = kind
                self.text = text
                self.message = message
            }
        }
    }

    extension Rule.Fork.Input.Answer {
        package func isReworded(from other: Self) -> Swift.Bool {
            kind == .refuses && other.kind == .refuses && text == other.text && message != other.message
        }

        package func isRefused(after other: Self) -> Swift.Bool {
            guard kind == .refuses, other.kind == .refuses, text != other.text else { return false }
            let (ours, theirs) = (given, other.given)
            return ours.starts(with: theirs) || theirs.starts(with: ours)
        }

        package static func told(_ theirs: [Self], _ ours: [Self], of operations: [Swift.String]) -> Swift.String? {
            let apart = zip(theirs, ours).enumerated().filter { $0.element.0 != $0.element.1 }
            guard let index = (apart.first { !($0.element.0.kind == .refuses && $0.element.1.kind == .refuses) } ?? apart.first)?.offset
            else { return nil }
            let (before, after) = Self.differing(theirs[index].said, ours[index].said)
            return "\(operations[index]): the original \(before); the fork \(after)"
        }

        package static func differing(_ first: Swift.String, _ last: Swift.String) -> (Swift.String, Swift.String) {
            let same = zip(first, last).prefix { $0 == $1 }.count
            let start = Swift.max(0, same - 60)
            let lead = start > 0 ? "…" : ""
            return (lead + Self.cut(Swift.String(first.dropFirst(start))), lead + Self.cut(Swift.String(last.dropFirst(start))))
        }

        package static func cut(_ text: Swift.String) -> Swift.String { text.count > 240 ? "\(text.prefix(240))…" : text }

        private var given: [Swift.String] { text.split(separator: Rule.Fork.Input.separator).map(Swift.String.init) }

        package var said: Swift.String {
            let words = [text, message].filter { !$0.isEmpty }.joined(separator: " then ")
            return words.isEmpty ? kind.rawValue : "\(kind.rawValue) \(words)"
        }
    }
#endif
