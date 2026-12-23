#if Command
    import Foundation
    import Rule
    import Rule_Source_Policy
    import Testing

    extension Rule.Source.Policy {
        @Suite
        struct Qualification {
            static let expression: NSRegularExpression? = {
                let lines = Rule.Source.Policy.current.lint.document.contents.split(separator: "\n")
                guard let start = lines.firstIndex(where: { $0.hasSuffix("swift_error_qualification:") }) else { return nil }
                guard let line = lines[start...].first(where: { $0.contains("regex: '") }) else { return nil }
                let pattern = line.split(separator: "'", maxSplits: 1)[1].dropLast()
                do {
                    return try NSRegularExpression(pattern: String(pattern))
                } catch {
                    return nil
                }
            }()

            static func matches(_ source: String) -> Bool {
                guard let expression else { return false }
                let range = NSRange(source.startIndex..., in: source)
                return expression.firstMatch(in: source, range: range) != nil
            }

            @Test
            func `a backtick-quoted name that starts with Error is not a reference`() {
                #expect(Self.expression != nil)
                #expect(!Self.matches("extension `Error Tests` {"))
                #expect(!Self.matches("@Suite struct `Error codes preserve their value` {}"))
            }

            @Test
            func `a bare Error reference is still found`() {
                #expect(Self.matches("func f() -> Error {"))
                #expect(Self.matches("func g<E: Error>(_ e: E) {}"))
                #expect(!Self.matches("func f() -> Swift.Error {"))
            }
        }
    }
#endif
