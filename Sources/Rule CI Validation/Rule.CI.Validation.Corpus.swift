#if Command
    package import File_System
    import Product_Macro
    package import Rule
    import Tagged

    import struct Swift.String

    extension Rule.CI.Validation {
        @Memberwise
        package struct Corpus: Sendable {
            package let root: Swift.String
        }
    }

    extension Rule.CI.Validation.Corpus {
        internal func ruleDirectories(matching prefix: Swift.String = "") throws(Rule.CI.Validation.Defect) -> [File.Path.Component] {
            guard let names = names(below: "") else {
                throw Rule.CI.Validation.Defect.unreadableSubject(root: root)
            }
            var directories: [File.Path.Component] = []
            for name in names.sorted() where name.hasPrefix(prefix) && isFolder(below: name) {
                do throws(File.Path.Component.Error) { directories.append(try File.Path.Component(name)) } catch {
                    throw Rule.CI.Validation.Defect.unreadableSubject(root: "\(root)/\(name)")
                }
            }
            return directories
        }

        package func scenarios(in directory: File.Path.Component) throws(Rule.CI.Validation.Defect) -> [Scenario] {
            var scenarios: [Scenario] = []
            for expectation in Expectation.allCases.sorted(by: { "\($0.directory)" < "\($1.directory)" }) {
                let kind = "\(directory)/\(expectation.directory)"
                guard isFolder(below: kind) else { continue }
                let names = names(below: kind) ?? []
                for name in names.sorted() where isFolder(below: "\(kind)/\(name)") {
                    scenarios.append(
                        Scenario(
                            directory: directory,
                            expectation: expectation,
                            name: name,
                            root: "\(root)/\(kind)/\(name)"
                        )
                    )
                }
            }
            return scenarios
        }

        private func location(_ relative: Swift.String) -> File.Directory? {
            do { return try File.Directory(validating: relative.isEmpty ? root : "\(root)/\(relative)") } catch { return nil }
        }

        private func names(below relative: Swift.String) -> [Swift.String]? {
            location(relative).flatMap(Rule::Rule.CI.Validation.names(at:))
        }

        private func isFolder(below relative: Swift.String) -> Bool {
            location(relative).map { File($0.path).stat.isDirectory } ?? false
        }
    }
#endif
