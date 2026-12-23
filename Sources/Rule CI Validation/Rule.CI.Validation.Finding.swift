#if Command
    import Product_Macro
    package import Rule

    import struct Swift.String

    extension Rule.CI.Validation {
        @Memberwise
        package struct Finding: Sendable, Equatable, Comparable {
            package let repository: Rule::Rule.Repository.Slug
            package let rule: Code
            package let message: String
        }
    }

    extension Rule.CI.Validation.Finding {

        package var tsv: String {
            var flattened = ""
            flattened.reserveCapacity(message.count)
            for character in message {
                flattened.append(character == "\t" || character == "\n" ? " " : character)
            }
            return "\(repository)\t\(rule)\t\(flattened)"
        }

        package static func < (lhs: Self, rhs: Self) -> Bool { lhs.tsv < rhs.tsv }
    }
#endif
