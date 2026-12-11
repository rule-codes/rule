public import Rule

extension Rule.Fork.Closure {
    public struct Entry: Swift.Sendable, Swift.Hashable {
        public var upstream: Upstream
        public var need: Need
        public var standing: Standing

        public init(upstream: Upstream, need: Need, standing: Standing) {
            self.upstream = upstream
            self.need = need
            self.standing = standing
        }
    }
}

extension Rule.Fork.Closure.Entry {
    public var line: Swift.String {
        let what: Swift.String
        switch standing {
        case .forked(let repository): what = "forked as \(repository)"
        case .wanted: what = "to fork as \(upstream.fork)"
        case .unread: what = "to fork as \(upstream.fork); its manifest could not be read"
        case .replaced(let reason): what = "not forked: \(reason)"
        }
        return "\(upstream.repository) (\(need.rawValue)): \(what)"
    }
}
