#if Command
    import Product_Macro
    package import Rule

    extension Rule.Conformance {
        @Memberwise
        package struct Addition: Sendable, Hashable {
            package let subject: Subject
            package let conformance: Name
            package let parameters: [Swift.String]
        }
    }

    extension Rule.Conformance.Addition {
        package var line: Swift.String {
            let name = "Swift.\(conformance.spelled)"
            let clause = parameters.isEmpty ? "" : " where " + parameters.map { "\($0): \(name)" }.joined(separator: ", ")
            return "extension \(subject.name): \(name)\(clause) {}"
        }

        package static func appended(_ additions: [Self], to text: Swift.String) -> (text: Swift.String, lines: [Swift.Int: Self]) {
            var lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(Swift.String.init)
            if lines.last?.isEmpty == true { lines.removeLast() }
            var placed: [Swift.Int: Self] = [:]
            lines.append("")
            for addition in additions {
                if let condition = addition.subject.condition { lines.append("#if \(condition)") }
                lines.append(addition.line)
                placed[lines.count] = addition
                if addition.subject.condition != nil { lines.append("#endif") }
            }
            return (lines.joined(separator: "\n") + "\n", placed)
        }
    }
#endif
