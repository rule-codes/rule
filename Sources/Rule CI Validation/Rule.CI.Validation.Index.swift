import Environment
import Process
public import Rule_CI_Model
public import Rule_Model

import struct Swift.String

#if os(Windows)
    import WinSDK
#endif

extension Rule.CI.Validation {
    /// The paths a repository's Git index tracks, read with `git` in an
    /// environment that no user or system configuration reaches.
    public enum Index {}
}

extension Rule.CI.Validation.Index {
    /// Stage-0 pathnames from the real index. Records of any other shape are
    /// refused rather than treated as an empty index.
    package static func paths(
        in root: String,
        environment: [String: String] = Environment.Snapshot.current().values
    ) throws(Rule_Model::Rule.CI.Validation.EnvironmentDefect) -> [String] {
        let result = try git(
            ["ls-files", "--stage", "-z"],
            in: root,
            environment: environment
        )
        guard result.status == 0 else { throw .unreadableSubject(root: root) }
        if result.output.isEmpty { return [] }
        var paths: [String] = []
        for record in result.output.split(separator: 0, omittingEmptySubsequences: false).dropLast() {
            guard let tab = record.firstIndex(of: 9) else { throw .unreadableSubject(root: root) }
            let header = record[..<tab].split(separator: 32)
            let path = Swift.String(
                decoding: record[record.index(after: tab)...],
                as: Swift.UTF8.self
            )
            guard header.count == 3, header[2].elementsEqual([48]), !path.isEmpty
            else { throw .unreadableSubject(root: root) }
            paths.append(path)
        }
        guard result.output.last == 0 else { throw .unreadableSubject(root: root) }
        return paths
    }

    /// Retries an operation that a hosted Windows runner's real-time scanner
    /// can fail for a moment with `ERROR_SHARING_VIOLATION`. Elsewhere it
    /// runs the operation once.
    static func retryingTransientWindowsFailures<T>(
        attempts: Int = 10,
        _ operation: () throws -> T
    ) throws -> T {
        #if os(Windows)
            var lastError: Swift.Error?
            for attempt in 0..<attempts {
                do {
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
    ) throws(Rule_Model::Rule.CI.Validation.EnvironmentDefect) -> (
        status: Int32, output: [UInt8]
    ) {
        let executable: String
        do throws(Process.Error) {
            executable = try Process.Spawn.Executable.resolve(gitName)
        } catch {
            throw .missingSupportFile(path: "git")
        }
        do {
            let output = try Self.retryingTransientWindowsFailures {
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
            guard case .exited(let code) = output.status else {
                throw Rule_Model::Rule.CI.Validation.EnvironmentDefect.unreadableSubject(root: root)
            }
            return (code, output.stdout ?? [])
        } catch let defect as Rule_Model::Rule.CI.Validation.EnvironmentDefect {
            throw defect
        } catch {
            throw .unreadableSubject(root: root)
        }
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
