#if Command
    internal import Rule

    extension Rule.Readme {
        package enum Section: Swift.String, Sendable, Hashable, CaseIterable {
            case install = "## Install"
            case products = "## Products"
            case traits = "## Traits"
            case platforms = "## Platforms"
            case interface = "## Interface"
            case operations = "## Operations"
            case laws = "## Laws"
            case later = "## Later documents"
        }
    }

    extension Rule.Readme.Section {
        func holds(_ line: Swift.Substring) -> Swift.Bool {
            switch self {
            case .install:
                ["- `.package(", "- `.product(", "`.product(", Rule.Readme.Clash.named, Rule.Readme.Clash.shared].contains { line.hasPrefix($0) }

            case .products, .traits, .laws:
                Self.item(line).map(Self.kind) ?? false

            case .platforms:
                line.hasPrefix("- ") && line.dropFirst(2).allSatisfy { $0.isLetter || $0.isNumber || $0 == " " || $0 == "." }

            case .interface:
                line.hasPrefix("### ") || (Self.item(line).map(Self.kind) ?? false)

            case .operations:
                line.hasPrefix("### `") || (Self.item(line).map { $0.isEmpty || ($0.hasPrefix(": `") && $0.hasSuffix("`")) } ?? false)

            case .later:
                line.hasPrefix("- Follows ") || line.hasPrefix("- Does not follow ")
            }
        }

        private static func item(_ line: Swift.Substring) -> Swift.Substring? {
            guard line.hasPrefix("- `") else { return nil }
            let text = line.dropFirst(2)
            let count = text.prefix { $0 == "`" }.count
            var rest = text.dropFirst(count)
            while let tick = rest.firstIndex(of: "`") {
                let run = rest[tick...].prefix { $0 == "`" }
                rest = rest[run.endIndex...]
                if run.count == count { return rest }
            }
            return nil
        }

        private static func kind(_ rest: Swift.Substring) -> Swift.Bool {
            guard !rest.isEmpty else { return true }
            guard rest.hasPrefix(" ("), rest.hasSuffix(")") else { return false }
            let words = rest.dropFirst(2).dropLast().split(separator: " ")
            return words.count <= 2 && words.allSatisfy { $0.allSatisfy(\.isLetter) }
        }
    }
#endif
