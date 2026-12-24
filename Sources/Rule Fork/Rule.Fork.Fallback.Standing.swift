#if Command
    package import Rule

    extension Rule.Fork.Fallback {
        package enum Standing: Swift.Sendable, Swift.Hashable {
            case open(Swift.String)
            case unread(Swift.String)
            case closed(Swift.String)
            case foreign(Swift.String)
            case unnamed
        }
    }

    extension Rule.Fork.Fallback.Standing {
        package init(among standings: [Rule.Fork.Fallback.Standing]) {
            self = standings.min { $0.rank < $1.rank } ?? .unnamed
        }

        private var rank: Swift.Int {
            switch self {
            case .open: 0
            case .unread: 1
            case .closed: 2
            case .foreign: 3
            case .unnamed: 4
            }
        }

        package var fails: Swift.Bool {
            switch self {
            case .open, .unread: false
            case .closed, .foreign, .unnamed: true
            }
        }

        package var message: Swift.String {
            switch self {
            case .open(let issue): "not finished until \(issue) is closed"
            case .unread(let issue): "not finished, and the state of \(issue) could not be read"
            case .closed(let issue): "the fallback names \(issue), which is no open issue"
            case .foreign(let issue): "the fallback names \(issue), which is in no package of rule.codes"
            case .unnamed: "the fallback names no issue as owner/name#number or its URL"
            }
        }
    }
#endif
