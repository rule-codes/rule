import Foundation
import PackagePlugin

@main
struct `Rule Commit`: BuildToolPlugin {
}

extension `Rule Commit` {
    func createBuildCommands(context: PluginContext, target: any Target) throws(Failure) -> [Command] {
        let git = Self.directory(of: context.package.directoryURL)
        let read = git.map(Self.commit(in:)) ?? (commit: "", inputs: [])
        let output = context.pluginWorkDirectoryURL.appending(path: "Rule.Application.Version+built.swift")
        let tool: PluginContext.Tool
        do { tool = try context.tool(named: "Rule Commit Writer") } catch { throw .tool(error) }
        return [
            .buildCommand(
                displayName: "Record the commit \(target.name) is built from",
                executable: tool.url,
                arguments: [read.commit, Self.path(of: context.package.directoryURL), Self.path(of: output)],
                inputFiles: read.inputs,
                outputFiles: [output]
            )
        ]
    }

    static func path(of url: URL) -> String {
        url.withUnsafeFileSystemRepresentation { $0.map { String(cString: $0) } } ?? url.path(percentEncoded: false)
    }

    static func text(at url: URL) -> String? {
        do { return try String(contentsOf: url, encoding: .utf8) } catch { return nil }
    }

    static func directory(of root: URL) -> URL? {
        let dotGit = root.appending(path: ".git")
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: dotGit.path(percentEncoded: false), isDirectory: &isDirectory) else {
            return nil
        }
        if isDirectory.boolValue { return dotGit }
        guard let text = Self.text(at: dotGit),
            let line = text.split(separator: "\n").first,
            line.hasPrefix("gitdir: ")
        else { return nil }
        let named = String(line.dropFirst("gitdir: ".count))
        return named.hasPrefix("/") ? URL(filePath: named) : root.appending(path: named)
    }

    static func commit(in git: URL) -> (commit: String, inputs: [URL]) {
        let head = git.appending(path: "HEAD")
        guard let text = Self.text(at: head) else { return ("", []) }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.hasPrefix("ref: ") else { return (Self.object(value), [head]) }
        let reference = String(value.dropFirst("ref: ".count))
        let common =
            Self.text(at: git.appending(path: "commondir"))
            .map { git.appending(path: $0.trimmingCharacters(in: .whitespacesAndNewlines)) } ?? git
        let loose = common.appending(path: reference)
        if let text = Self.text(at: loose) {
            return (Self.object(text.trimmingCharacters(in: .whitespacesAndNewlines)), [head, loose])
        }
        let packed = common.appending(path: "packed-refs")
        guard let text = Self.text(at: packed) else { return ("", [head]) }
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
