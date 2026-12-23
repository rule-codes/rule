#if Command
    import Rule

    extension Rule.Readme {
        package struct Fence: Sendable {
            private var open: (mark: Swift.Character, count: Swift.Int)?

            package init() {}
        }
    }

    extension Rule.Readme.Fence {
        package mutating func holds(_ line: Swift.Substring) -> Swift.Bool {
            let text = line.drop { $0 == " " }
            let mark = text.first ?? " "
            let run = text.prefix { $0 == mark }.count
            let after = text.dropFirst(run)
            let fences = (mark == "`" || mark == "~") && run >= 3 && line.count - text.count <= 3
            guard let open else {
                guard fences, mark == "~" || !after.contains("`") else { return false }
                self.open = (mark, run)
                return true
            }
            if fences, mark == open.mark, run >= open.count, after.allSatisfy({ $0 == " " || $0 == "\t" }) { self.open = nil }
            return true
        }
    }
#endif
