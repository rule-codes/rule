#if Command
    internal import Rule

    extension Rule.Readme {
        package static func handwritten(in text: Swift.String?) -> [Swift.String] {
            var found: [Swift.String] = []
            var fence = Fence()
            var heading: Swift.String?
            var generated = false
            var opening: Swift.String?
            for line in (text ?? "").split(separator: "\n", omittingEmptySubsequences: false) {
                let fenced = fence.holds(line)
                if !fenced, line.hasPrefix("## ") {
                    let title = Swift.String(line.trimmingSuffix { $0 == " " })
                    heading = title
                    if Section(rawValue: title) != nil {
                        generated = true
                    } else if Kept(rawValue: title) == nil {
                        found.append(title)
                    }
                    continue
                }
                guard !line.allSatisfy(\.isWhitespace) else { continue }
                if let heading {
                    guard let section = Section(rawValue: heading) else { continue }
                    if fenced || !section.holds(line) { found.append(Swift.String(line)) }
                } else if !fenced, line.hasPrefix("Class: ") || line.hasPrefix("Licence: ") {
                    generated = true
                } else if !fenced, line.hasPrefix("# ") || line.hasPrefix(vendored) {
                    continue
                } else if opening == nil, !fenced {
                    opening = Swift.String(line)
                } else {
                    found.append(Swift.String(line))
                }
            }
            if let opening, !generated { found.insert(opening, at: 0) }
            return found
        }
    }
#endif
