#if Command
    import File_System
    import Kernel
    import Process
    import Rule

    extension Rule.Application.Version {
        enum Release {}
    }

    extension Rule.Application.Version.Release {
        static let location: Swift.String = "https://github.com/rule-codes/rule/releases/download/build"

        static let repository: Swift.String = "https://github.com/rule-codes/rule"

        static var asset: Swift.String? {
            #if os(Linux) && arch(x86_64)
                "rule-linux-x86_64"
            #elseif os(macOS) && arch(arm64)
                "rule-macos-arm64"
            #else
                nil
            #endif
        }

        static var compression: (suffix: Swift.String, tool: Swift.String) {
            #if os(macOS)
                ("gz", "gzip")
            #else
                ("xz", "xz")
            #endif
        }

        static func commits(of asset: Swift.String) -> [Swift.String]? {
            guard let text = Self.output("curl", ["-fsSL", "--max-time", "30", "\(location)/\(asset).commits"]) else {
                return nil
            }
            let commits = text.split(separator: "\n").map(Swift.String.init).filter(Self.commit)
            return commits.isEmpty ? nil : commits
        }

        static func head() -> Swift.String? {
            guard let text = Self.output("git", ["ls-remote", repository, "refs/heads/main"]) else { return nil }
            let head = Swift.String(text.prefix(40))
            return Self.commit(head) ? head : nil
        }

        static func install(_ asset: Swift.String, at path: Swift.String) throws(Rule.Error) {
            let directory = path.lastIndex(of: "/").map { Swift.String(path[..<$0]) } ?? "."
            let staging = "\(directory.isEmpty ? "" : directory)/.rule-\(Kernel.Process.ID.current)"
            let compressed = "\(staging).\(compression.suffix)"
            defer {
                for leftover in [staging, compressed] {
                    guard let leftover = Rule.Application.Version.path(leftover),
                        File.System.Stat.exists(at: leftover)
                    else { continue }
                    do throws(File.System.Delete.Error) {
                        try File.System.Delete.delete(at: leftover)
                    } catch {}
                }
            }
            let url = "\(location)/\(asset).\(compression.suffix)"
            guard Self.output("curl", ["-fsSL", "--max-time", "600", "-o", compressed, url]) != nil else {
                throw .process("cannot download \(url)")
            }
            guard Self.output(compression.tool, ["-d", "-f", compressed]) != nil else {
                throw .process("cannot expand \(compressed) with \(compression.tool)")
            }
            guard let file = Rule.Application.Version.path(staging), let target = Rule.Application.Version.path(path) else {
                throw .filesystem("\(staging) or \(path) is not a path")
            }
            do throws(File.System.Metadata.Permissions.Error) {
                try File.System.Metadata.Permissions.set(.executable, at: file)
            } catch {
                throw .filesystem("cannot make \(staging) executable: \(error)")
            }
            do throws(File.System.Move.Error) {
                try File.System.Move.move(
                    from: file,
                    to: target,
                    options: .init(overwrite: true)
                )
            } catch {
                throw .filesystem("cannot replace \(path): \(error)")
            }
        }

        static func commit(_ text: Swift.String) -> Swift.Bool {
            text.utf8.count == 40 && text.utf8.allSatisfy { (0x30...0x39).contains($0) || (0x61...0x66).contains($0) }
        }

        private static func output(_ executable: Swift.String, _ arguments: [Swift.String]) -> Swift.String? {
            let output: Process.Output
            do throws(Process.Error) {
                output = try Process.Spawn.run(.init(executable: executable, arguments: arguments, stdout: .pipe, stderr: .pipe))
            } catch {
                return nil
            }
            guard case .exited(0) = output.status else { return nil }
            return Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
        }
    }
#endif
