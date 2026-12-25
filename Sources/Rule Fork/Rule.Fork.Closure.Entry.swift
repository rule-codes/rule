#if Command
    import Product_Macro
    package import Rule

    extension Rule.Fork.Closure {
        @Memberwise
        package struct Entry: Swift.Sendable, Swift.Hashable {
            package var upstream: Upstream
            package var use: Use
            package var standing: Standing
            package var fork: Swift.String
        }
    }

    extension Rule.Fork.Closure.Entry {
        package var line: Swift.String {
            let what: Swift.String
            switch standing {
            case .forked(let repository): what = "forked as \(repository)"
            case .wanted: what = "to fork as \(fork)"
            case .unread: what = "not judged, its sources could not be read"
            case .replaced(let reason): what = "not forked, \(reason)"
            case .removed: what = "to take out, unless its behaviour reaches users (then state it with --noticed)"
            case .original: what = "stays the original"
            case .kept(let reason): what = "stays the original, \(reason)"
            }
            return "\(upstream.repository): \(what): \(use.words)"
        }
    }
#endif
