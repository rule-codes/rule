#if Command
    package import File_System
    import Product_Macro
    package import Rule
    import Tagged

    import struct Swift.String

    extension Rule.CI.Validation {
        @Memberwise
        package struct Corpus: Sendable {
            package let root: String
        }
    }

    extension Rule.CI.Validation.Corpus {
        internal func ruleDirectories(matching prefix: String = "") throws(Rule.CI.Validation.Defect) -> [File.Path.Component] {
            guard let names = Rule::Rule.CI.Validation.names(at: root) else {
                throw Rule.CI.Validation.Defect.unreadableSubject(root: root)
            }
            var directories: [File.Path.Component] = []
            for name in names.sorted() where name.hasPrefix(prefix) && isDirectory("\(root)/\(name)") {
                do throws(File.Path.Component.Error) { directories.append(try File.Path.Component(name)) } catch {
                    throw Rule.CI.Validation.Defect.unreadableSubject(root: "\(root)/\(name)")
                }
            }
            return directories
        }

        package func scenarios(in directory: File.Path.Component) throws(Rule.CI.Validation.Defect) -> [Scenario] {
            var scenarios: [Scenario] = []
            for expectation in Expectation.allCases.sorted(by: { $0.directory < $1.directory }) {
                let path = "\(root)/\(directory)/\(expectation.directory)"
                guard isDirectory(path) else { continue }
                let names = (Rule::Rule.CI.Validation.names(at: path)) ?? []
                for name in names.sorted() where isDirectory("\(path)/\(name)") {
                    scenarios.append(
                        Scenario(
                            directory: directory,
                            expectation: expectation,
                            name: name,
                            root: "\(path)/\(name)"
                        )
                    )
                }
            }
            return scenarios
        }

        private func isDirectory(_ path: String) -> Bool {
            Rule::Rule.CI.Validation.isDirectory(path)
        }
    }
#endif
