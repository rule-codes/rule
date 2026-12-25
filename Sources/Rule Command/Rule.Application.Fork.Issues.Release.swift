#if Command
    import JSON
    import Rule

    extension Rule.Application.Fork.Issues {
        struct Release: Sendable, Equatable {
            var tag: Swift.String
            var native: [Swift.String]?
            var advisories: [Advisory]?
        }
    }

    extension Rule.Application.Fork.Issues.Release {
        static let native = ["c", "h", "cc", "cpp", "cxx", "hh", "hpp", "inc", "m", "mm", "s", "asm"]

        static func version(_ tag: Swift.String) -> Swift.String? {
            let number = tag.first == "v" ? Swift.String(tag.dropFirst()) : tag
            let parts = number.split(separator: ".", omittingEmptySubsequences: false)
            guard parts.count > 1, parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }) else { return nil }
            return number
        }

        static func newer(_ tag: Swift.String, than other: Swift.String) -> Swift.Bool {
            guard let left = version(tag), let right = version(other) else { return false }
            return Rule.Application.Fork.Grew.newer(left, than: right)
        }

        static func tags(_ listed: Swift.String, after matches: Swift.String, to latest: Swift.String) -> [Swift.String] {
            var tags: [Swift.String] = []
            for line in listed.split(separator: "\n") {
                guard let start = line.firstRange(of: "refs/tags/") else { continue }
                let tag = Swift.String(line[start.upperBound...])
                guard newer(tag, than: matches), !newer(tag, than: latest), !tags.contains(tag) else { continue }
                tags.append(tag)
            }
            if !tags.contains(latest) { tags.append(latest) }
            return tags.sorted { newer($1, than: $0) }
        }

        static func native(in changed: Swift.String) -> [Swift.String] {
            changed.split(separator: "\n").map(Swift.String.init).filter { path in
                guard let dot = path.lastIndex(of: "."), path[dot...].firstIndex(of: "/") == nil else { return false }
                return native.contains(path[path.index(after: dot)...].lowercased())
            }
        }
    }
#endif
