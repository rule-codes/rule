public import Rule

extension Rule.Fork.Closure {
    public struct Upstream: Swift.Sendable, Swift.Hashable {
        public let owner: Swift.String
        public let name: Swift.String
        public let address: Swift.String

        public init(owner: Swift.String, name: Swift.String, address: Swift.String) {
            self.owner = owner
            self.name = name
            self.address = address
        }
    }
}

extension Rule.Fork.Closure.Upstream {
    public static func == (lhs: Self, rhs: Self) -> Swift.Bool {
        lhs.repository.lowercased() == rhs.repository.lowercased()
    }

    public func hash(into hasher: inout Swift.Hasher) {
        hasher.combine(repository.lowercased())
    }
}

extension Rule.Fork.Closure.Upstream {
    public init?(_ text: Swift.String) {
        var rest = Swift.Substring(text.trimmingPrefix(while: \.isWhitespace))
        while rest.last?.isWhitespace == true || rest.last == "/" { rest.removeLast() }
        if rest.hasSuffix(".git") { rest.removeLast(4) }
        let address: Swift.String
        if let scheme = rest.firstRange(of: "://") {
            address = Swift.String(rest)
            rest = rest[scheme.upperBound...]
            guard let slash = rest.firstIndex(of: "/") else { return nil }
            rest = rest[rest.index(after: slash)...]
        } else if rest.hasPrefix("git@"), let colon = rest.firstIndex(of: ":") {
            address = Swift.String(rest)
            rest = rest[rest.index(after: colon)...]
        } else {
            address = "https://github.com/\(rest)"
        }
        let parts = rest.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else { return nil }
        self.init(owner: Swift.String(parts[0]), name: Swift.String(parts[1]), address: address)
    }

    public var repository: Swift.String { "\(owner)/\(name)" }

    public var fork: Swift.String { "rule-forks/\(owner)-\(name)" }
}
