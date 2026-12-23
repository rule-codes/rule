#if Command
    package import Rule

    extension Rule.Coverage {
        package enum State: Sendable, Hashable {
            case green
            case red
            case empty
            case notbuilt
        }
    }

    extension Rule.Coverage.State {
        package init(functions: [Rule.Coverage.Function]?, declared: Swift.Int) {
            guard let functions else {
                self = declared == 0 ? .empty : .red
                return
            }
            if functions.isEmpty {
                self = declared == 0 ? .empty : .red
            } else {
                self = functions.contains { $0.count == 0 && $0.exception == nil } ? .red : .green
            }
        }

        package init(functions: [Rule.Coverage.Function]?, declared: [Swift.String: Swift.Int], broken: [Swift.String] = []) {
            let total = declared.values.reduce(0, +)
            guard let functions else {
                self = !broken.isEmpty ? .notbuilt : total == 0 ? .empty : .red
                return
            }
            let measured = Swift.Set(functions.map(\.target))
            if declared.contains(where: { $0.value > 0 && !measured.contains($0.key) }) {
                self = .red
                return
            }
            self = .init(functions: functions, declared: total)
        }

        package static func broken(_ output: Swift.String, root: Swift.String) -> [Swift.String] {
            let rootPrefix = root.hasSuffix("/") ? root : root + "/"
            var found: Swift.Set<Swift.String> = []
            for line in Self.plain(output).split(separator: "\n") where line.contains(": error:") {
                guard let start = line.firstIndex(of: "/") else { continue }
                let path = line[start...].prefix { $0 != ":" }
                if let range = path.firstRange(of: "/checkouts/") {
                    let name = path[range.upperBound...].prefix { $0 != "/" }
                    if !name.isEmpty { found.insert(Swift.String(name)) }
                    continue
                }
                guard !path.hasPrefix(rootPrefix), let sources = path.firstRange(of: "/Sources/") else { continue }
                if let name = path[..<sources.lowerBound].split(separator: "/").last { found.insert(Swift.String(name)) }
            }
            return found.sorted()
        }

        package static func plain(_ text: Swift.String) -> Swift.String {
            guard text.contains("\u{1B}") else { return text }
            var result = ""
            var escaping = false
            for character in text {
                if escaping {
                    if character.isLetter { escaping = false }
                    continue
                }
                if character == "\u{1B}" {
                    escaping = true
                    continue
                }
                result.append(character)
            }
            return result
        }

        package var spelled: Swift.String {
            switch self {
            case .green: "green"
            case .red: "red"
            case .empty: "empty"
            case .notbuilt: "notbuilt"
            }
        }
    }
#endif
