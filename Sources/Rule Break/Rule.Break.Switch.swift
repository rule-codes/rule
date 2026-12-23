#if Command
    internal import Rule

    extension Rule.Break {
        package enum Switch {}
    }

    extension Rule.Break.Switch {
        package static let variable = "RULE_BREAK"

        package static let file = "Rule Break Switch.swift"

        static let function = "__ruleBreak"

        package static let source = """
            @_silgen_name("getenv")
            nonisolated private func __ruleBreakVariable(_ name: Swift.UnsafePointer<Swift.CChar>) -> Swift.UnsafePointer<Swift.CChar>?

            nonisolated private let __ruleBreakNumber: Swift.Int = {
                guard let text = __ruleBreakVariable("\(variable)") else { return -1 }
                return Swift.Int(Swift.String(cString: text)) ?? -1
            }()

            @usableFromInline nonisolated func __ruleBreak(_ number: Swift.Int) -> Swift.Bool { number == __ruleBreakNumber }

            @usableFromInline nonisolated func __ruleBreak(_ number: Swift.Int, _ value: Swift.Bool) -> Swift.Bool {
                number == __ruleBreakNumber ? !value : value
            }

            """

        package static func manifest(_ text: Swift.String) -> Swift.String {
            var text = text
            while let strict = text.firstRange(of: ".treatAllWarnings(as: .error)") {
                var end = strict.upperBound
                if end < text.endIndex, text[end] == "," { end = text.index(after: end) }
                text.removeSubrange(strict.lowerBound..<end)
            }
            return text
        }
    }
#endif
