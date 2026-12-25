#if Command
    import Product_Macro
    package import Rule

    extension Rule.Fork.Closure {
        @Memberwise
        package struct Upstream: Swift.Sendable, Swift.Hashable {
            package let owner: Swift.String
            package let name: Swift.String
            package let address: Swift.String
        }
    }

    extension Rule.Fork.Closure.Upstream {
        package static func == (lhs: Rule.Fork.Closure.Upstream, rhs: Rule.Fork.Closure.Upstream) -> Swift.Bool {
            lhs.repository.description.lowercased() == rhs.repository.description.lowercased()
        }

        package func hash(into hasher: inout Swift.Hasher) {
            hasher.combine(repository.description.lowercased())
        }
    }

    extension Rule.Fork.Closure.Upstream {
        package init?(_ text: Swift.String) {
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

        package var repository: Rule::Rule.Repository.Slug { .init(owner: owner, name: name) }

        package var fork: Swift.String { fork(under: nil) }

        package func fork(under licence: Swift.String?) -> Swift.String {
            let words = (licence ?? "").lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
            let isBSD = words.contains("redistributions of source code") && words.contains("neither the name")
            return Rule::Rule.Repository.Slug(owner: owner, name: name).fork(licensed: isBSD ? "BSD-3-Clause" : nil).description
        }
    }
#endif
