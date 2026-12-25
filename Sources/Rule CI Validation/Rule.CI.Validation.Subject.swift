#if Command
    import File_System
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
            let file: File.Path
            do { file = try File.Path(path) } catch { return nil }
            guard File.System.Stat.exists(at: file) else { return nil }
            guard let text = Rule::Rule.CI.Validation.text(at: file) else {
                throw Rule.CI.Validation.Defect.unreadableFile(path: path)
            }
            return text
        }
    }
#endif
