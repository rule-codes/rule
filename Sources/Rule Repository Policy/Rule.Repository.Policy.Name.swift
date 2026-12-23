#if Command
    public import Git
    public import Rule

    extension Rule.Repository.Policy {
        public enum Name {}
    }

    extension Rule.Repository.Policy.Name {
        public static func messages(in tracked: [Git.Path]) -> [Swift.String] {
            clashes(in: tracked) + refusals(in: tracked) + lengths(in: tracked)
        }

        static func clashes(in tracked: [Git.Path]) -> [Swift.String] {
            var seen: [Swift.String: (path: Swift.String, name: Swift.Substring)] = [:]
            var told: Swift.Set<[Swift.UInt8]> = []
            var messages: [Swift.String] = []
            for path in tracked.sorted(by: { "\($0)".utf8.lexicographicallyPrecedes("\($1)".utf8) }) {
                var parent = ""
                var folded = ""
                for name in path.components {
                    parent += parent.isEmpty ? "\(name)" : "/\(name)"
                    folded += "/\(name.lowercased())"
                    guard let first = seen[folded] else {
                        seen[folded] = (parent, name)
                        continue
                    }
                    guard !first.name.utf8.elementsEqual(name.utf8) else { continue }
                    guard told.insert(Swift.Array(parent.utf8)).inserted else { break }
                    messages.append(
                        "`\(first.path)` and `\(parent)` are one name on macOS and Windows, which ignore case and how an accent is encoded, "
                            + "so Git keeps one of the two there. \(remedy(name))"
                    )
                    break
                }
            }
            return messages
        }

        static func refusals(in tracked: [Git.Path]) -> [Swift.String] {
            var told: Swift.Set<Swift.Substring> = []
            return tracked.sorted().compactMap { path in
                for name in path.components {
                    guard let refusal = Rule.Repository.Name.refusal(name) else { continue }
                    guard told.insert(name).inserted else { return nil }
                    return "`\(path)` cannot be checked out by Git on Windows: \(refusal). Rename it, such as `\(allowed(name))`."
                }
                return nil
            }
        }

        static func lengths(in tracked: [Git.Path]) -> [Swift.String] {
            let longest = Rule.Repository.Name.longest
            return tracked.sorted().filter { "\($0)".utf16.count > longest }.map { path in
                "`\(path)` has \("\(path)".utf16.count) characters, over \(longest): Windows allows 260 for a whole path, "
                    + "the folder of the checkout included. Shorten a folder or the file's name."
            }
        }

        static func remedy(_ name: Swift.Substring) -> Swift.String {
            guard !name.hasSuffix(".swift") else {
                return "Mend the design, so that the two things they hold become one or read differently."
            }
            var parts = name.split(separator: ".", omittingEmptySubsequences: false).map { Swift.String($0) }
            let end = parts.count > 1 ? parts.popLast().map { ".\($0)" } ?? "" : ""
            return "Rename one, such as `\(parts.joined(separator: ".")) 2\(end)`."
        }

        static func allowed(_ name: Swift.Substring) -> Swift.String {
            var kept = Swift.String(name.map { "<>:\"\\|?*".contains($0) ? "-" : $0 })
            while kept.hasSuffix(" ") || kept.hasSuffix(".") { kept.removeLast() }
            return kept.isEmpty || Rule.Repository.Name.refusal(kept[...]) != nil ? "file-\(kept)" : kept
        }
    }
#endif
