#if Command
    internal import Path
    package import Rule
    import Rule_Composition

    extension Rule.Fork.Oracle {
        package enum Round: Swift.Sendable, Swift.Equatable {
            case compiled
            case aside(gaps: [Gap], files: [Swift.String])
            case stopped(Swift.String)
        }
    }

    extension Rule.Fork.Oracle.Round {
        package init(
            output: Swift.String,
            succeeded: Swift.Bool,
            roots: [Swift.String: Swift.String],
            tests: Swift.Set<Swift.String> = ["Tests"],
            number: Swift.Int
        ) {
            var gaps: [Rule.Fork.Oracle.Gap] = []
            var seen: Swift.Set<Rule.Fork.Oracle.Gap> = []
            var files: [Swift.String] = []
            var outside: Swift.String?
            var first: Swift.String?
            for reported in Rule.Composition.Log.plain(output).split(separator: "\n") {
                let line = Swift.Substring(reported.replacing(": fatal error: ", with: ": error: "))
                guard line.contains(": error: ") || line.hasPrefix("error: ") else { continue }
                if first == nil { first = Swift.String(line) }
                guard let place = Self.place(inError: line),
                    let file = Path::Path(checking: place.path), let root = Self.root(of: file, in: roots)
                else { continue }
                let below = place.path.dropFirst(root.key.count + 1)
                let inside = root.value.isEmpty ? Swift.String(below) : "\(root.value)/\(below)"
                guard let slash = inside.firstIndex(of: "/"), tests.contains(Swift.String(inside[..<slash])) else {
                    if outside == nil { outside = "\(inside):\(place.line):\(place.column): error: \(place.message)" }
                    continue
                }
                let gap = Rule.Fork.Oracle.Gap(
                    kind: .compile,
                    file: Path::Path(checking: inside),
                    line: place.line,
                    column: place.column,
                    symbol: Self.symbol(in: place.message),
                    message: place.message,
                    round: number
                )
                guard seen.insert(gap).inserted else { continue }
                gaps.append(gap)
                if !files.contains(inside) { files.append(inside) }
            }
            self =
                if let outside {
                    .stopped(outside)
                } else if !files.isEmpty {
                    .aside(gaps: gaps, files: files)
                } else if succeeded {
                    .compiled
                } else {
                    .stopped(first ?? "the build failed and its output names no error")
                }
        }

        private static func root(
            of path: Path::Path,
            in roots: [Swift.String: Swift.String]
        ) -> (key: Swift.String, value: Swift.String)? {
            let path = path.string
            var end = path.endIndex
            while let slash = path[..<end].lastIndex(of: "/") {
                let key = Swift.String(path[..<slash])
                if let value = roots[key] { return (key, value) }
                end = slash
            }
            return nil
        }

        static func place(
            inError line: Swift.Substring
        ) -> (path: Swift.String, line: Swift.Int, column: Swift.Int, message: Swift.String)? {
            if let path = Rule.Composition.path(inError: line) {
                let rest = line.dropFirst(path.count + 1)
                let numbers = rest.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false)
                guard numbers.count > 2, let marker = rest.firstRange(of: ": error: ") else { return nil }
                return (path, Swift.Int(numbers[0]) ?? 0, Swift.Int(numbers[1]) ?? 0, Swift.String(rest[marker.upperBound...]))
            }
            guard line.hasPrefix("error: /") else { return nil }
            let rest = line.dropFirst("error: ".count)
            var search = rest.startIndex
            while let colon = rest[search...].firstIndex(of: ":") {
                let after = rest[rest.index(after: colon)...]
                let first = after.prefix { $0.isASCII && $0.isNumber }
                let tail = after.dropFirst(first.count)
                let second = tail.dropFirst().prefix { $0.isASCII && $0.isNumber }
                if !first.isEmpty, tail.hasPrefix(":"), !second.isEmpty, tail.dropFirst(1 + second.count).hasPrefix(" ") {
                    let message = tail.dropFirst(2 + second.count)
                    return (Swift.String(rest[..<colon]), Swift.Int(first) ?? 0, Swift.Int(second) ?? 0, Swift.String(message))
                }
                search = rest.index(after: colon)
            }
            return nil
        }

        static func symbol(in message: Swift.String) -> Swift.String {
            guard let open = message.firstIndex(of: "'") else { return "" }
            let rest = message[message.index(after: open)...]
            guard let close = rest.firstIndex(of: "'") else { return "" }
            return Swift.String(rest[..<close])
        }
    }
#endif
