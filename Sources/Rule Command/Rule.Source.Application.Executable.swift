#if Command
    import Environment
    import File_System
    import Kernel
    import Process
    import Rule
    import Rule_Source

    extension Rule.Source.Application.Executable {
        static func running() throws(Rule.Error) -> Self {
            .local(executable: "\(try Self.path())")
        }

        static func path() throws(Rule.Error) -> File.Path {
            guard let argument = CommandLine.arguments.first, !argument.isEmpty else {
                throw .configuration("the running rule executable has no command path")
            }
            if argument.contains("/") {
                let path: File.Path
                do throws(Path::Path.Error) {
                    path = try File.Path(argument)
                } catch {
                    throw .configuration("the running rule command path is invalid: \(error)")
                }
                return try regular(path)
            }
            guard let environmentPath = Environment.read("PATH") else {
                throw .configuration("PATH is not available, so the running executable cannot be found")
            }
            let component: File.Path.Component
            do throws(File.Path.Component.Error) {
                component = try File.Path.Component(argument)
            } catch {
                throw .configuration("the running rule command name is invalid: \(error)")
            }
            for value in Process.Spawn.Executable.directories(in: environmentPath) where !value.isEmpty {
                let directory: File.Directory
                do throws(Path::Path.Error) {
                    directory = try File.Directory(validating: Swift.String(value))
                } catch {
                    continue
                }
                do {
                    return try regular(directory[file: component].path)
                } catch {}
            }
            throw .configuration("cannot resolve the running rule executable named \(argument) through PATH")
        }

        private static func regular(_ path: File.Path) throws(Rule.Error) -> File.Path {
            let resolved: File.Path
            do throws(File.System.Canonical.Error) {
                resolved = try File.System.Canonical.resolve(path)
            } catch {
                throw .configuration("cannot resolve the rule executable \(path): \(error)")
            }
            let info: File.System.Metadata.Info
            do throws(Kernel.File.Stats.Error) {
                info = try File.System.Stat.info(at: resolved, links: false ? .followed : .unfollowed)
            } catch {
                throw .configuration("cannot inspect the rule executable \(resolved): \(error)")
            }
            guard info.type == .regular else {
                throw .configuration("the rule executable is not a regular file: \(resolved)")
            }
            return resolved
        }
    }
#endif
