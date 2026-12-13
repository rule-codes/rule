package import Rule

extension Rule.Fork.Closure {
    package struct Edge: Swift.Sendable, Swift.Hashable {
        package var upstream: Upstream
        package var need: Need

        package init(upstream: Upstream, need: Need) {
            self.upstream = upstream
            self.need = need
        }
    }
}
