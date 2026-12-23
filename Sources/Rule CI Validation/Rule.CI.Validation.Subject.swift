#if Command
    import Product_Macro
    package import Rule

    import struct Swift.String

    extension Rule.CI.Validation {
        @Memberwise
        package struct Subject: Sendable, Equatable {
            package let repository: Rule::Rule.Repository.Slug
            package let root: String
        }
    }

    extension Rule.CI.Validation.Subject {

        package func path(_ relative: String) -> String {
            relative.isEmpty ? root : "\(root)/\(relative)"
        }

        package func text(at relative: String) throws(Rule.CI.Validation.Defect) -> String? {
            let path = path(relative)
            guard Rule::Rule.CI.Validation.exists(path) else { return nil }
            guard let text = Rule::Rule.CI.Validation.text(at: path) else {
                throw Rule.CI.Validation.Defect.unreadableFile(path: path)
            }
            return text
        }
    }
#endif
