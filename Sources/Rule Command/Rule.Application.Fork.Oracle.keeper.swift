#if Command
    import File_System
    import Package_Manager
    import Package_Manager_Model
    import Process
    import Rule
    import Rule_Composition

    extension Rule.Application.Fork.Oracle {
        static let keeper: Swift.String = "RuleForkOracle.swift"

        static func difference(of file: Swift.String, from theirs: Swift.String, to ours: Swift.String) async throws(Rule::Rule.Error) -> [Swift.String] {
            let arguments = [Package.Manager.launcher, "git", "diff", "--no-index", "--no-color", "--no-ext-diff", "--", "\(theirs)/\(file)", "\(ours)/\(file)"]
            let output = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) -> Process.Output in
                do throws(Process.Error) {
                    return try Process.Spawn.run(.init(executable: arguments[0], arguments: Swift.Array(arguments.dropFirst()), stdout: .pipe, stderr: .pipe))
                } catch {
                    throw .process("cannot run git diff on \(file): \(error)")
                }
            }
            switch output.status {
            case .exited(code: 0): return []
            case .exited(code: 1): break
            default: throw .process("git diff on \(file) ended \(output.status): \(Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self))")
            }
            let lines = Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self).split(separator: "\n", omittingEmptySubsequences: false).map(Swift.String.init)
            let shown = lines.last?.isEmpty == true ? lines.dropLast() : lines[...]
            guard let first = shown.firstIndex(where: { $0.hasPrefix("@@") }) else { return ["the two are not the same, and are no text"] }
            return Swift.Array(shown[first...])
        }

        static func files(of folder: Swift.String, in root: Swift.String) throws(Rule::Rule.Error) -> [Swift.String] {
            let path = try Rule.Application.Compose.path("\(root)/\(folder)")
            guard File(path).stat.isDirectory else { return [] }
            var files: [Swift.String] = []
            do throws(File.Directory.Walk.Error) {
                try File.Directory(path).walk.files { file in
                    let name = "\(file.path)"
                    if name.hasPrefix("\(root)/"), !name.hasSuffix("/\(Self.keeper)") { files.append(Swift.String(name.dropFirst(root.count + 1))) }
                    return .continue
                }
            } catch {
                throw .filesystem("cannot list \(root)/\(folder): \(error)")
            }
            return files.sorted()
        }

        static func compare(_ folders: Swift.Set<Swift.String>, of clone: Swift.String, with checkout: Swift.String) async throws(Rule::Rule.Error) {
            for folder in folders.sorted() {
                for file in try Self.files(of: folder, in: clone) {
                    guard File(try Rule.Application.Compose.path("\(checkout)/\(file)")).stat.exists else {
                        print("the fork has not the original's test file \(file)")
                        continue
                    }
                    let lines = try await Self.difference(of: file, from: clone, to: checkout)
                    guard !lines.isEmpty else { continue }
                    print("the fork's test file is not the original's: \(file)")
                    for line in lines { print("  | \(line)") }
                }
            }
        }

        static func replace(
            _ aside: [(file: Swift.String, text: Swift.String)],
            uncompiled: [Swift.String],
            in package: Swift.String,
            from checkout: Swift.String,
            originals: Swift.String
        ) async throws(Rule::Rule.Error) -> [Swift.String] {
            var replaced: [Swift.String] = []
            for (file, text) in aside where uncompiled.contains(file) {
                guard let ours = Rule.Application.Fork.Surface.text("\(checkout)/\(file)") else { continue }
                guard ours != text else { continue }
                try Rule.Application.Compose.make(Swift.String("\(originals)/\(file)".dropLast(file.split(separator: "/").last?.count ?? 0)))
                try Rule.Application.Compose.write(text, at: "\(originals)/\(file)")
                print("the original's test file does not compile at the original's own tag either, so the fork's file of that path is in its place: \(file)")
                for line in try await Self.difference(of: file, from: originals, to: checkout) { print("  | \(line)") }
                replaced.append(file)
            }
            guard !replaced.isEmpty else { return [] }
            for (file, text) in aside {
                let ours = replaced.contains(file) ? Rule.Application.Fork.Surface.text("\(checkout)/\(file)") : nil
                try Rule.Application.Compose.write(ours ?? text, at: "\(package)/\(file)")
            }
            return replaced
        }
    }
#endif
