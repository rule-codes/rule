package import Rule

extension Rule.Coverage {
    package enum State: Sendable, Hashable {
        case green
        case red
        case excepted
    }
}

extension Rule.Coverage.State {
    package init(functions: [Rule.Coverage.Function]?, declared: Swift.Int) {
        guard let functions else {
            self = declared == 0 ? .excepted : .red
            return
        }
        if functions.isEmpty, declared == 0 {
            self = .excepted
        } else {
            self = functions.contains { $0.count == 0 } ? .red : .green
        }
    }

    package var spelled: Swift.String {
        switch self {
        case .green: "green"
        case .red: "red"
        case .excepted: "excepted"
        }
    }
}
