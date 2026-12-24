#if Command
    internal import Rule

    extension Rule.Readme {
        package enum Kept: Swift.String, Sendable, Hashable, CaseIterable {
            case leftOut = "## Left out"
            case notice = "## Notice"
        }
    }

    extension Rule.Readme.Kept {
        var reason: Swift.String {
            switch self {
            case .leftOut: "what a package leaves out stays stated"
            case .notice: "a third-party licence notice stays"
            }
        }

        package func section(in text: Swift.String?) -> Swift.String? {
            var kept: [Substring] = []
            var inside = false
            var fence = Rule.Readme.Fence()
            for line in (text ?? "").split(separator: "\n", omittingEmptySubsequences: false) {
                if !fence.holds(line), line.hasPrefix("## ") { inside = line.trimmingSuffix(while: { $0 == " " }) == rawValue }
                if inside { kept.append(line) }
            }
            while kept.last?.allSatisfy({ $0 == " " }) == true { kept.removeLast() }
            return kept.isEmpty ? nil : kept.joined(separator: "\n")
        }
    }
#endif
