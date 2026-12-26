internal import Rule

extension Rule.Checkout {
    struct Facts {
        private var own: [Swift.String: Swift.Set<Swift.String>] = [:]
        private var reach: [Swift.String: Swift.Set<Swift.String>] = [:]
        private var tested: [Swift.String: Swift.String] = [:]
        private var names: Swift.Set<Swift.String> = []
    }
}

extension Rule.Checkout.Facts {
    var targets: [Rule.Checkout.Target] {
        names.map { .init(name: $0, own: own[$0] ?? [], reach: reach[$0] ?? [], tested: tested[$0]) }
    }

    mutating func read(_ name: Swift.String) {
        names.insert(name)
    }

    mutating func add(_ key: Rule.Checkout.Key, _ value: Swift.String, to name: Swift.String) {
        names.insert(name)
        switch key {
        case .own: own[name, default: []].insert(value)
        case .reach: reach[name, default: []].insert(value)
        case .tested: tested[name] = value
        case .repository, .folder, .dependency, .target, .kind, .leaf, .inferred, .store, .read: break
        }
    }
}
