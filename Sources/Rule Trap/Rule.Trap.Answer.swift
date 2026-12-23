#if Command
    internal import JSON
    package import Rule

    extension Rule.Trap {
        package struct Answer: Sendable, Hashable {
            package let key: Swift.String
            package let safe: Swift.Bool
            package let reason: Swift.String

            package init(key: Swift.String, safe: Swift.Bool, reason: Swift.String) {
                self.key = key
                self.safe = safe
                self.reason = reason
            }
        }
    }

    extension Rule.Trap.Answer {
        package static func read(_ text: Swift.String) throws(Rule.Error) -> [Rule.Trap.Answer] {
            var answers: [Rule.Trap.Answer] = []
            for line in text.split(separator: "\n") {
                let object: JSON
                do throws(JSON.Error) {
                    object = try JSON.parse(Swift.String(line))
                } catch {
                    throw .unmeasured("an answer is not JSON: \(error)")
                }
                guard let key = Swift.String(object["key"] as JSON?), let reason = Swift.String(object["reason"] as JSON?), !reason.isEmpty
                else { throw .unmeasured("an answer needs a key and a reason: \(line)") }
                answers.append(.init(key: key, safe: object["safe"].serialize() == "true", reason: reason))
            }
            return answers
        }
    }
#endif
