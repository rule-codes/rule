#if Command
    import Foundation
    import Process
    import Rule
    import Testing

    import struct Swift.String

    @testable import Rule_CI_Validation

    struct Scratch: ~Copyable {
        let repository: Rule::Rule.Repository.Slug
        let root: String

        init(repository: Rule::Rule.Repository.Slug = .init(owner: "rule-codes-test", name: "fixture")) {
            self.repository = repository
            self.root = NSTemporaryDirectory() + "rule-ci-tests/" + UUID().uuidString
            do {
                try FileManager.default.createDirectory(
                    atPath: root,
                    withIntermediateDirectories: true
                )
            } catch {
                Issue.record(error, "the scratch folder was not made")
            }
        }

        var subject: Rule.CI.Validation.Subject {
            Rule.CI.Validation.Subject(repository: repository, root: root)
        }

        func write(_ contents: String, to relative: String) {
            let path = root + "/" + relative
            do {
                try Rule.CI.Validation.Index.retryingTransientWindowsFailures {
                    try FileManager.default.createDirectory(
                        atPath: (path as NSString).deletingLastPathComponent,
                        withIntermediateDirectories: true
                    )
                }
                try Rule.CI.Validation.Index.retryingTransientWindowsFailures {
                    try Data(contents.utf8).write(to: URL(fileURLWithPath: path))
                }
            } catch {
                Issue.record(error, "\(relative) was not written")
            }
        }

        func path(_ relative: String) -> String { root + "/" + relative }

        @discardableResult
        func git(_ arguments: [String], environment: [String: String]? = nil) throws(Fault) -> Int32 {
            do {
                let executable = try Process.Spawn.Executable.resolve("git")
                var merged = ProcessInfo.processInfo.environment
                if let environment {
                    merged.merge(environment) { _, value in value }
                }
                let output = try Process.Spawn.run(
                    .init(
                        executable: executable,
                        arguments: ["-C", root] + arguments,
                        environment: merged,
                        stdin: .inherit,
                        stdout: .pipe,
                        stderr: .pipe
                    )
                )
                guard case .exited(let code) = output.status else { return -1 }
                return code
            } catch {
                throw Fault(error)
            }
        }

        deinit {
            do {
                try FileManager.default.removeItem(atPath: root)
            } catch {
                Issue.record(error, "the scratch folder was not removed")
            }
        }
    }
#endif
