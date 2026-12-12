public import Rule

extension Rule.CI.Canon {
    public struct Gitignore: Sendable, Equatable {

        public let text: String

        public init(_ text: String) {
            self.text = text
        }
    }
}

extension Rule.CI.Canon.Gitignore {
    public static let terminator = "# ========== END CANONICAL =========="

    public var isGenerated: Bool {
        text.firstRange(of: Self.terminator) != nil
    }

    public var generatedPrefix: String? {
        guard let range = text.firstRange(of: Self.terminator) else { return nil }
        return String(text[text.startIndex..<range.upperBound]) + "\n"
    }
}
