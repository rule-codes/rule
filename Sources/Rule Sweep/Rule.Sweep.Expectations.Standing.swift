#if Command
    import Rule

    extension Rule.Sweep.Expectations {
        struct Standing: Sendable {
            var tests: [Test] = []
            var declared: Swift.Set<Swift.String> = []
            var untouched: Swift.Set<Swift.String> = []
            var gone: Swift.Set<Swift.String> = []
        }
    }

    extension Rule.Sweep.Expectations.Standing {
        private static let keywords: Swift.Set<Swift.String> = [
            "actor", "associatedtype", "case", "class", "enum", "func", "let", "macro", "protocol", "struct", "typealias", "var",
        ]

        mutating func declare(_ text: Swift.String) {
            var last: Swift.Substring.UTF8View = ""[...].utf8
            for word in text.utf8.split(whereSeparator: { !Self.isPart($0) }) {
                if last.count > 2, let keyword = Swift.String(last), Self.keywords.contains(keyword), let name = Swift.String(word) { declared.insert(name) }
                last = word
            }
        }

        private static func isPart(_ byte: Swift.UInt8) -> Swift.Bool {
            switch byte {
            case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"), UInt8(ascii: "0")...UInt8(ascii: "9"), UInt8(ascii: "_"): true
            default: byte > 127
            }
        }
    }
#endif
