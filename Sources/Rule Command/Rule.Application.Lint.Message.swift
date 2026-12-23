#if Command
    package import File_System
    package import Git
    package import Git_Client
    import Rule

    extension Rule.Application.Lint {
        package enum Message {}
    }

    extension Rule.Application.Lint.Message {
        package static func faults(in message: Swift.String) -> [Swift.String] {
            var lines = message.split(separator: "\n", omittingEmptySubsequences: false)
            while let last = lines.last, last.allSatisfy(\.isWhitespace) { lines.removeLast() }
            guard let subject = lines.first else { return [] }
            var faults: [Swift.String] = []
            if subject.count > 72 {
                faults.append("its first line is \(subject.count) characters, and at most 72 are allowed")
            }
            let separated = lines.count < 2 || lines[1].allSatisfy(\.isWhitespace)
            if !separated { faults.append("its second line is not empty") }
            let body = lines.dropFirst(separated ? 2 : 1).count
            if body > 5 { faults.append("its body is \(body) lines, and at most 5 are allowed") }
            return faults
        }

        package static func unpushed(at root: File.Path, git: Git.Client) -> [Swift.String] {
            do throws(Git.Client.Error) {
                let head = try git.head(at: root)
                let pushed: Git.Object.ID
                do throws(Git.Client.Error) {
                    pushed = try git.head("@{upstream}", at: root)
                } catch {
                    pushed = try git.head("refs/remotes/origin/main", at: root)
                }
                return try git.commits(after: pushed, through: head, at: root).flatMap { commit in
                    faults(in: commit.message).map { fault in
                        "commit \("\(commit.id)".prefix(12)): error: [commit message] \(fault); it is not pushed yet, so amend or rebase it"
                    }
                }
            } catch {
                return []
            }
        }
    }
#endif
