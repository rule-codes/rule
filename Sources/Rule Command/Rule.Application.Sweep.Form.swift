#if Command
    import Byte
    import File_System
    import Git
    import Git_Client
    import NIST_FIPS_180_4
    import Rule
    import Rule_Composition

    extension Rule.Application.Sweep {
        enum Form {}
    }

    extension Rule.Application.Sweep.Form {
        static let version = "0.1.0"

        static func content(of commit: Git.Object.ID, in root: Swift.String) throws(Rule::Rule.Error) -> Swift.String {
            let path = try Rule.Application.Compose.path(root)
            let names = try manifests(in: root)
            let release = try Rule.Application.Tag.Release(version)
            var written = ""
            let tree: Swift.String
            do throws(Git.Client.Error) {
                let client = Git.Client()
                tree = try client.tree(of: commit, at: path).description
                for name in names {
                    guard let file = Git.Path(rawValue: name), let bytes = try client.contents(of: file, at: commit, in: path) else { continue }
                    let text = Swift.String(decoding: bytes, as: Swift.UTF8.self)
                    let released = release.manifest(text)
                    if released != text { written += "\(name)\n\(released)\n" }
                }
            } catch {
                throw .repository("cannot read the content of \(root) at \(commit): \(error)")
            }
            guard !written.isEmpty else { return tree }
            return "\(tree):\(NIST.FIPS.`180-4`.SHA256.digest(written.utf8.map(Byte.init(_:))).hex)"
        }

        @discardableResult
        static func apply(to root: Swift.String) throws(Rule::Rule.Error) -> Git.Object.ID {
            let path = try Rule.Application.Compose.path(root)
            let release = try Rule.Application.Tag.Release(version)
            var changed: [Swift.String] = []
            for name in try manifests(in: root) {
                let file = "\(root)/\(name)"
                let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path(file))
                let released = release.manifest(text)
                guard released != text else { continue }
                try Rule.Application.Compose.write(released, at: file)
                changed.append(name)
            }
            let head: Git.Object.ID
            do throws(Git.Client.Error) {
                let client = Git.Client()
                if !changed.isEmpty {
                    try client.configure("user.name", "rule", at: path)
                    try client.configure("user.email", "rule@rule.codes", at: path)
                    try client.configure("commit.gpgsign", "false", at: path)
                    try client.add(changed, at: path)
                    _ = try client.commit(message: "Release form", at: path)
                }
                head = try client.head(at: path)
                if try client.head("refs/heads/main", at: path) != head {
                    try client.branch("main", at: head, in: path)
                }
            } catch {
                throw .repository("cannot derive the release form of \(root): \(error)")
            }
            try Rule.Application.Compose.make("\(root)/.git/refs/tags")
            try Rule.Application.Compose.write("\(head)\n", at: "\(root)/.git/refs/tags/\(version)")
            return head
        }

        static func restore(_ root: Swift.String, to commit: Git.Object.ID) throws(Rule::Rule.Error) {
            let path = try Rule.Application.Compose.path(root)
            do throws(Git.Client.Error) {
                let client = Git.Client()
                try client.checkout(detached: commit, at: path)
                try client.branch("main", at: commit, in: path)
            } catch {
                throw .repository("cannot put \(root) back at \(commit): \(error)")
            }
        }

        private static func manifests(in root: Swift.String) throws(Rule::Rule.Error) -> [Swift.String] {
            var names = try Rule.Application.Sweep.Graph.entries(of: root)
                .filter { $0.hasPrefix("Package") && $0.hasSuffix(".swift") }
                .sorted()
            if File.System.Stat.exists(at: try Rule.Application.Compose.path("\(root)/Tests/Package.swift")) {
                names.append("Tests/Package.swift")
            }
            return names
        }
    }
#endif
