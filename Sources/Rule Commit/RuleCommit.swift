import Foundation
import PackagePlugin

@main
struct RuleCommit: BuildToolPlugin {
}

extension RuleCommit {
    func createBuildCommands(context: PluginContext, target: any Target) throws -> [Command] {
        let git = Self.directory(of: context.package.directoryURL)
        let read = git.map(Self.commit(in:)) ?? (commit: "", inputs: [])
        let output = context.pluginWorkDirectoryURL.appending(path: "Rule.Application.Lint+built.swift")
        return [
            .buildCommand(
                displayName: "Record the commit \(target.name) is built from",
                executable: try context.tool(named: "Rule Commit Writer").url,
                arguments: [read.commit, Self.path(of: output)],
                inputFiles: read.inputs,
                outputFiles: [output]
            )
        ]
    }

    static func path(of url: URL) -> String {
        url.withUnsafeFileSystemRepresentation { $0.map { String(cString: $0) } } ?? url.path(percentEncoded: false)
    }

    static func directory(of root: URL) -> URL? {
        let dotGit = root.appending(path: ".git")
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: dotGit.path(percentEncoded: false), isDirectory: &isDirectory) else {
            return nil
        }
        if isDirectory.boolValue { return dotGit }
        guard let text = try? String(contentsOf: dotGit, encoding: .utf8),
            let line = text.split(separator: "\n").first,
            line.hasPrefix("gitdir: ")
        else { return nil }
        let named = String(line.dropFirst("gitdir: ".count))
        return named.hasPrefix("/") ? URL(filePath: named) : root.appending(path: named)
    }

    static func commit(in git: URL) -> (commit: String, inputs: [URL]) {
        let head = git.appending(path: "HEAD")
        guard let text = try? String(contentsOf: head, encoding: .utf8) else { return ("", []) }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.hasPrefix("ref: ") else { return (Self.object(value), [head]) }
        let reference = String(value.dropFirst("ref: ".count))
        let common =
            (try? String(contentsOf: git.appending(path: "commondir"), encoding: .utf8))
            .map { git.appending(path: $0.trimmingCharacters(in: .whitespacesAndNewlines)) } ?? git
        let loose = common.appending(path: reference)
        if let text = try? String(contentsOf: loose, encoding: .utf8) {
            return (Self.object(text.trimmingCharacters(in: .whitespacesAndNewlines)), [head, loose])
        }
        let packed = common.appending(path: "packed-refs")
        guard let text = try? String(contentsOf: packed, encoding: .utf8) else { return ("", [head]) }
        for line in text.split(separator: "\n") {
            let fields = line.split(separator: " ")
            if fields.count == 2, fields[1] == reference {
                return (Self.object(String(fields[0])), [head, packed])
            }
        }
        return ("", [head, packed])
    }

    static func object(_ value: String) -> String {
        value.count == 40 && value.allSatisfy(\.isHexDigit) ? value : ""
    }
}
