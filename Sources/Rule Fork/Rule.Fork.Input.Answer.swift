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

        private var given: [Swift.String] { text.split(separator: Rule.Fork.Input.separator).map(Swift.String.init) }

        package var said: Swift.String {
            let words = [text, message].filter { !$0.isEmpty }.joined(separator: " then ")
            return words.isEmpty ? kind.rawValue : "\(kind.rawValue) \(words)"
        }
    }
#endif
