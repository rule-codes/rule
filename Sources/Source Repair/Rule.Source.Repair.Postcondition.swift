#if Command
    extension Rule.Source.Repair {
        package enum Postcondition: Hashable, Sendable {
            case file(path: Swift.String, digest: Swift.String)
            case absent(path: Swift.String)
        }
    }

    extension Rule.Source.Repair.Postcondition: JSON.Coded {

        package static var coder: Coder { Coder() }
    }
#endif
