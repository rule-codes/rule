public import Rule

extension Rule.Fork.Closure {
    public struct Edge: Swift.Sendable, Swift.Hashable {
        public var upstream: Upstream
        public var need: Need

        public init(upstream: Upstream, need: Need) {
            self.upstream = upstream
            self.need = need
        }
    }
}
