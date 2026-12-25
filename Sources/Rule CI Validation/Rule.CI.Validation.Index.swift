#if Command
    import Environment
    package import Git
    import Process
    package import Rule

    import struct Swift.String

    #if os(Windows)
        import WinSDK
    #endif

    extension Rule.CI.Validation {
        package enum Index {}
    }

    extension Rule.CI.Validation.Index {
        package static func paths(
            in root: String,
            environment: [String: String] = Environment.Snapshot.current().values
        ) throws(Rule::Rule.CI.Validation.Defect) -> [Git.Path] {
            let result = try git(
                ["ls-files", "--stage", "-z"],
                in: root,
                environment: environment
            )
            guard result.status == 0 else {
                let said = Swift.String(decoding: result.error, as: Swift.UTF8.self)
                throw .unreadableSubject(root: root, reason: "git ls-files ended with \(result.status): \(said)")
            }
            if result.output.isEmpty { return [] }
            var paths: [Git.Path] = []
            for record in result.output.split(separator: 0, omittingEmptySubsequences: false).dropLast() {
                guard let tab = record.firstIndex(of: 9) else { throw .unreadableSubject(root: root, reason: Self.unread(record)) }
                let header = record[..<tab].split(separator: 32)
                let path = Swift.String(
                    decoding: record[record.index(after: tab)...],
                    as: Swift.UTF8.self
                )
                guard header.count == 3, header[2].elementsEqual([48]), let path = Git.Path(rawValue: path)
                else { throw .unreadableSubject(root: root, reason: Self.unread(record)) }
                paths.append(path)
            }
            guard result.output.last == 0 else {
                throw .unreadableSubject(root: root, reason: "git ls-files gave a list that does not end")
            }
            return paths
        }

        private static func unread(_ record: [UInt8].SubSequence) -> String {
            "git ls-files gave a record that cannot be read: \(Swift.String(decoding: record, as: Swift.UTF8.self))"
        }

        static func retryingTransientWindowsFailures<T, Failure: Swift.Error>(
            attempts: Int = 10,
            _ operation: () throws(Failure) -> T
        ) throws(Failure) -> T {
            #if os(Windows)
                var lastError: Failure?
                for attempt in 0..<attempts {
                    do throws(Failure) {
                        return try operation()
                    } catch {
                        lastError = error
                        if attempt + 1 < attempts {
                            var milliseconds: UInt32 = 50
                            for _ in 0..<attempt where milliseconds < 1000 {
                                milliseconds *= 2
                            }
                            WinSDK.Sleep(min(milliseconds, 1000))
                        }
                    }
                }
                guard let lastError else {
                    preconditionFailure("a retried operation runs at least once")
                }
                throw lastError
            #else
                return try operation()
            #endif
        }

        static func git(
            _ arguments: [String],
            in root: String,
            environment: [String: String] = Environment.Snapshot.current().values
        ) throws(Rule::Rule.CI.Validation.Defect) -> (
            status: Int32, output: [UInt8], error: [UInt8]
        ) {
            let executable: String
            do throws(Process.Error) {
                executable = try Process.Spawn.Executable.resolve(gitName)
            } catch {
                throw .missingSupportFile(path: "git")
            }
            let output: Process.Output
            do throws(Process.Error) {
                output = try Self.retryingTransientWindowsFailures { () throws(Process.Error) -> Process.Output in
                    try Process.Spawn.run(
                        .init(
                            executable: executable,
                            arguments: ["-C", root] + arguments,
                            environment: controlledGitEnvironment(environment, executable: executable),
                            stdin: .inherit,
                            stdout: .pipe,
                            stderr: .pipe
                        )
                    )
                }
            } catch {
                throw .unreadableSubject(root: root, reason: "git did not start: \(error)")
            }
            guard case .exited(let code) = output.status else {
                throw .unreadableSubject(root: root, reason: "git was ended: \(output.status)")
            }
            return (code, output.stdout ?? [], output.stderr ?? [])
        }

        private static var gitName: String {
            #if os(Windows)
                "git.exe"
            #else
                "git"
            #endif
        }

        private static func controlledGitEnvironment(
            _ ambient: [String: String],
            executable: String
        ) -> [String: String] {
            #if os(Windows)
                let null = "NUL"
            #else
                let null = "/dev/null"
            #endif
            var environment: [String: String] = [
                "GIT_CONFIG_NOSYSTEM": "1",
                "GIT_CONFIG_GLOBAL": null,
                "HOME": null,
                "LC_ALL": "C",
                "PATH": executable.directoryPortion,
                "XDG_CONFIG_HOME": null,
            ]
            #if os(Windows)
                for name in [
                    "SystemRoot", "SystemDrive", "windir", "ComSpec",
                    "TEMP", "TMP", "USERPROFILE", "ALLUSERSPROFILE",
                ] {
                    if let value = ambient.first(where: {
                        $0.key.lowercased() == name.lowercased()
                    })?.value {
                        environment[name] = value
                    }
                }
            #endif
            return environment
        }
    }
#endif
