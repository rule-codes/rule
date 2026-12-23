#if Command
    import Rule

    extension Rule.Sweep.Expectations {
        struct Call: Sendable, Hashable {
            let name: Swift.String
            let labels: [Swift.String]
        }
    }

    extension Rule.Sweep.Expectations.Call {
        typealias Word = Rule.Sweep.Expectations.Word

        static func all(in words: [Word]) -> Swift.Set<Self> {
            var found: Swift.Set<Self> = []
            for index in words.indices where words[index] == .mark("(") {
                guard let name = name(before: index, in: words) else { continue }
                found.insert(Self(name: name, labels: labels(from: index + 1, in: words)))
            }
            return found
        }

        private static func name(before index: Swift.Int, in words: [Word]) -> Swift.String? {
            var place = index - 1
            if place >= 0, words[place] == .mark(">") {
                var depth = 0
                while place >= 0 {
                    if words[place] == .mark(">") { depth += 1 }
                    if words[place] == .mark("<") { depth -= 1 }
                    place -= 1
                    if depth == 0 { break }
                }
            }
            guard place >= 0, let name = words[place].name, name.first.map({ $0.isLetter || $0 == "_" }) ?? false else { return nil }
            return name == "init" && place > 1 ? words[place - 2].name ?? name : name
        }

        private static func labels(from start: Swift.Int, in words: [Word]) -> [Swift.String] {
            var labels: [Swift.String] = []
            var depth = 0
            var isStart = true
            for index in words[start...].indices {
                let word = words[index]
                if depth == 0, word == .mark(")") { break }
                if isStart {
                    let isLabelled = index + 1 < words.endIndex && words[index + 1] == .mark(":")
                    labels.append(isLabelled ? words[index].name ?? "_" : "_")
                    isStart = false
                }
                switch word {
                case .mark("("), .mark("["), .mark("{"): depth += 1
                case .mark(")"), .mark("]"), .mark("}"): depth -= 1
                case .mark(",") where depth == 0: isStart = true
                default: break
                }
            }
            return labels
        }
    }
#endif
