#if Command
    import File_System
    import JSON
    import Process
    import Rule
    import Rule_Fork

    extension Rule.Application.Fork {
        static func comparison(of repository: Swift.String, matching version: Swift.String, at path: Swift.String) async throws(Rule::Rule.Error) -> JSON {
            let location = Rule::Rule.Fork.Oracle.Original.location(of: repository)
            let text = try await Rule.Inventory.text(path, from: location, as: "census's comparison of \(repository)", option: "--comparison")
            let comparison: JSON
            do throws(JSON.Error) {
                comparison = try JSON.parse(text)
            } catch {
                throw .configuration("census's comparison of \(repository) is no JSON: \(error)")
            }
            if let other = Rule::Rule.Fork.Oracle.Original.other(in: comparison, than: version) {
                throw .configuration("census's comparison of \(repository) is with version \(other), and the fork matches \(version)")
            }
            return comparison
        }

        static func uncompiled(
            _ clone: Swift.String,
            of repository: Swift.String,
            matching version: Swift.String,
            comparison path: Swift.String,
            log: Swift.String
        ) async throws(Rule::Rule.Error) -> Swift.String? {
            let comparison: JSON
            do throws(Rule::Rule.Error) {
                comparison = try await Self.comparison(of: repository, matching: version, at: path)
            } catch {
                print("rule codes fork: \(error); the original is taken to compile here")
                return nil
            }
            guard Rule::Rule.Fork.Oracle.Original.stopped(comparison, on: Rule.Application.Compose.platformName) else { return nil }
            let run = try await Rule.Application.Compose().swift(["build"], in: File.Directory(try Rule.Application.Compose.path(clone)), log: log)
            if case .exited(code: 0) = run.status { return nil }
            return Rule::Rule.Fork.Oracle.Original.uncompiled(in: run.text, under: clone)
        }
    }
#endif
