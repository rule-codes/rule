#if Command
    package import Git
    package import Rule

    extension Rule.Fork.Follow {
        package struct File: Swift.Sendable, Swift.Hashable {
            package var mode: Swift.String
            package var object: Swift.String

            package init(mode: Swift.String, object: Swift.String) {
                self.mode = mode
                self.object = object
            }
        }
    }

    extension Rule.Fork.Follow.File {
        package static func files(listed output: Swift.String) throws(Git.Path.Error) -> [Git.Path: Rule.Fork.Follow.File] {
            var files: [Git.Path: Self] = [:]
            for record in output.split(separator: "\0") {
                let halves = record.split(separator: "\t", maxSplits: 1)
                guard halves.count == 2 else { continue }
                let fields = halves[0].split(separator: " ")
                guard fields.count == 3 else { continue }
                files[try Git.Path(Swift.String(halves[1]))] = Self(mode: Swift.String(fields[0]), object: Swift.String(fields[2]))
            }
            return files
        }
    }
#endif
