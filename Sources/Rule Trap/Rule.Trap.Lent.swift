#if Command
    internal import Rule

    extension Rule.Trap {
        struct Lent {
            let kind: Kind
            let writes: Swift.Int
        }
    }

    extension Rule.Trap.Lent {
        enum Kind {
            case count(of: Swift.String)
            case buffer
        }

        var reason: Swift.String {
            switch kind {
            case .count: "the library checks the count when the closure returns"
            case .buffer: "the library checks that the closure keeps the buffer"
            }
        }
    }
#endif
