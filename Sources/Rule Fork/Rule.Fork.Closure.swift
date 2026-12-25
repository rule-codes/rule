#if Command
    import Product_Macro
    package import Rule

    extension Rule.Fork {
        @Memberwise
        package struct Closure: Swift.Sendable, Swift.Hashable {
            package var upstream: Upstream
            package var entries: [Entry]
        }
    }

    extension Rule.Fork.Closure {
        package static let replaced: [Swift.String: Swift.String] = [
            "swift-syntax": "coupled to the toolchain",
            "swift-foundation": "coupled to the toolchain",
            "swift-testing": "coupled to the toolchain",
            "swift-docc": "coupled to the toolchain",
            "swift-docc-plugin": "a tool, coupled to the toolchain's swift-docc",
        ]

        package static let kept: [Swift.String: Swift.String] = [
            "apple/swift-crypto": "a fork would only keep Apple's code and BoringSSL, so forks take Apple's own",
            "apple/swift-certificates": "a fork would only keep Apple's code, so forks take Apple's own",
        ]

        package static func reason(_ upstream: Upstream) -> Swift.String? { replaced[upstream.name.lowercased()] }

        package init(
            upstream: Upstream,
            noticed: Swift.Set<Upstream> = [],
            package: @escaping (Upstream) -> Package?,
            fork: @escaping (Upstream) -> Swift.String?
        ) {
            var search = Search(root: upstream, stated: noticed, package: package, fork: fork)
            search.settle(upstream)
            var entries: [Entry] = []
            for node in search.order {
                guard let use = search.uses[node] else { continue }
                let standing: Standing
                if let reason = Self.reason(node) {
                    standing = .replaced(reason)
                } else if search.read(node) == nil {
                    standing = .unread
                } else {
                    switch use {
                    case .inner: standing = .removed
                    case .tests: standing = fork(node).map(Standing.forked) ?? .original

                    case .noticed:
                        let kept = fork(node) == nil ? Self.kept[node.repository.description.lowercased()] : nil
                        standing = kept.map(Standing.kept) ?? fork(node).map(Standing.forked) ?? .wanted

                    case .brought(let by, _): standing = .kept("which \(by.repository) brings in")

                    case .tested, .bringing: standing = fork(node).map(Standing.forked) ?? .wanted
                    }
                }
                entries.append(Entry(upstream: node, use: use, standing: standing, fork: node.fork(under: search.read(node)?.licence)))
            }
            self.init(upstream: upstream, entries: entries)
        }

        package static func forks(in inventory: Rule.Inventory) -> [Upstream: Swift.String] {
            var forks: [Upstream: Swift.String] = [:]
            for row in inventory.forks {
                guard let upstream = row.upstream.flatMap(Upstream.init), forks[upstream] == nil else { continue }
                forks[upstream] = row.repository.description
            }
            return forks
        }

        package var wanted: [Entry] {
            entries.filter { $0.standing == .wanted || $0.standing == .unread }
        }

        package var report: Swift.String {
            var lines = ["rule codes fork closure: \(upstream.address)"]
            for (index, entry) in entries.enumerated() {
                lines.append("\(index + 1). \(entry.line)")
            }
            func count(_ holds: (Standing) -> Swift.Bool) -> Swift.Int { entries.count { holds($0.standing) } }
            lines.append(
                "rule codes fork closure: \(entries.count) packages beneath \(upstream.repository): "
                    + "\(count { $0 == .wanted }) to fork, "
                    + "\(count { if case .forked = $0 { true } else { false } }) forked, "
                    + "\(count { $0 == .removed }) to take out, "
                    + "\(count { $0 == .original }) original in tests, "
                    + "\(count { if case .kept = $0 { true } else { false } }) kept as the original, "
                    + "\(count { if case .replaced = $0 { true } else { false } }) not forked, "
                    + "\(count { $0 == .unread }) not judged"
            )
            return lines.joined(separator: "\n")
        }
    }

    extension Rule.Fork.Closure {
        static func calls(in manifest: Swift.String) -> [(name: Swift.String, arguments: Swift.ArraySlice<Swift.Character>)] {
            let text = Swift.Array(Self.uncommented(manifest))
            var found: [(name: Swift.String, arguments: Swift.ArraySlice<Swift.Character>)] = []
            var index = 0
            while index < text.count {
                guard let call = Self.calls.first(where: { Self.starts(text, at: index, with: $0) }),
                    let end = Self.close(text, from: index + call.count - 1)
                else {
                    index += 1
                    continue
                }
                found.append((call, text[(index + call.count)..<end]))
                index = end + 1
            }
            return found
        }

        package static func edges(in manifest: Swift.String) -> [Edge] {
            var dependencies: [(upstream: Upstream, names: Swift.Set<Swift.String>)] = []
            var named: [Swift.String: Swift.Bool] = [:]
            for (call, arguments) in Self.calls(in: manifest) {
                if call == ".package(" {
                    if let address = Self.literal(after: "url:", in: arguments).first, let upstream = Upstream(address) {
                        var names: Swift.Set<Swift.String> = [upstream.name.lowercased()]
                        if let name = Self.literal(after: "name:", in: arguments).first { names.insert(name.lowercased()) }
                        if !dependencies.contains(where: { $0.upstream == upstream }) {
                            dependencies.append((upstream, names))
                        }
                    }
                } else {
                    let test = call == ".testTarget("
                    for name in Self.literal(after: "package:", in: arguments) {
                        named[name.lowercased(), default: false] = named[name.lowercased(), default: false] || !test
                    }
                }
            }
            return dependencies.map { dependency in
                let library = dependency.names.contains { named[$0] == true }
                return Edge(upstream: dependency.upstream, need: library ? .library : .tests)
            }
        }

        static let calls = [
            ".package(", ".testTarget(", ".target(", ".executableTarget(", ".macro(", ".plugin(", ".systemLibrary(", ".binaryTarget(",
        ]

        static func starts(_ text: [Swift.Character], at index: Swift.Int, with prefix: Swift.String) -> Swift.Bool {
            var position = index
            for character in prefix {
                guard position < text.count, text[position] == character else { return false }
                position += 1
            }
            return true
        }

        static func close(_ text: [Swift.Character], from open: Swift.Int) -> Swift.Int? {
            var depth = 0
            var quoted = false
            var index = open
            while index < text.count {
                let character = text[index]
                if quoted {
                    if character == "\\" {
                        index += 1
                    } else if character == "\"" {
                        quoted = false
                    }
                } else if character == "\"" {
                    quoted = true
                } else if character == "(" {
                    depth += 1
                } else if character == ")" {
                    depth -= 1
                    if depth == 0 { return index }
                }
                index += 1
            }
            return nil
        }

        static func literal(after label: Swift.String, in text: Swift.ArraySlice<Swift.Character>) -> [Swift.String] {
            let text = Swift.Array(text)
            var found: [Swift.String] = []
            var index = 0
            while index < text.count {
                guard Self.starts(text, at: index, with: label), index == 0 || !Self.word(text[index - 1]) else {
                    index += 1
                    continue
                }
                index += label.count
                while index < text.count, text[index].isWhitespace { index += 1 }
                guard index < text.count, text[index] == "\"" else { continue }
                index += 1
                var value = ""
                while index < text.count, text[index] != "\"" {
                    value.append(text[index])
                    index += 1
                }
                found.append(value)
            }
            return found
        }

        static func word(_ character: Swift.Character) -> Swift.Bool {
            character.isLetter || character.isNumber || character == "_"
        }

        static func uncommented(_ text: Swift.String) -> Swift.String {
            let characters = Swift.Array(text)
            var result = ""
            var quoted = false
            var index = 0
            while index < characters.count {
                let character = characters[index]
                let next: Swift.Character? = index + 1 < characters.count ? characters[index + 1] : nil
                if quoted {
                    result.append(character)
                    if character == "\\", let next {
                        result.append(next)
                        index += 1
                    } else if character == "\"" {
                        quoted = false
                    }
                } else if character == "/", next == "/" {
                    while index < characters.count, characters[index] != "\n" { index += 1 }
                    continue
                } else if character == "/", next == "*" {
                    index += 2
                    while index + 1 < characters.count, !(characters[index] == "*" && characters[index + 1] == "/") { index += 1 }
                    index += 2
                    continue
                } else {
                    if character == "\"" { quoted = true }
                    result.append(character)
                }
                index += 1
            }
            return result
        }
    }
#endif
