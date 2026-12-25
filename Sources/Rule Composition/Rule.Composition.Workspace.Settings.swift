#if Command
    package import File_System
    internal import JSON
    package import Rule

    extension Rule.Composition.Workspace {
        package struct Settings: Swift.Sendable, Swift.Equatable {
            let document: Document
        }
    }

    extension Rule.Composition.Workspace.Settings {
        package init(at file: File.Path) throws(Rule.Error) {
            let text = try Rule.Composition.text(at: file)
            do throws(JSON.Error) {
                document = try Document(jsonString: text)
            } catch {
                throw .configuration("\(file) does not hold a workspace's settings: \(error)")
            }
        }
    }
#endif
