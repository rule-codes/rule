#if Command
    import Environment
    import File_System
    import Git
    import Git_Client
    import JSON
    import Rule
    import Rule_Composition

    extension Rule.Application.Sweep {
        struct Pinned: Sendable {
            let heads: [Swift.String: Head]
            let graph: [Swift.String: Rule::Rule.Composition.Plan.Node]
            let directory: Swift.String
        }
    }

    extension Rule.Application.Sweep.Pinned {
        static let file = ".swiftpm/configuration/mirrors.json"

        static let variable = "SWIFTPM_MIRROR_CONFIG"

        static func environment(naming mirrors: File.Path?) -> [Swift.String: Swift.String] {
            var environment = Environment.read.all()
            environment[variable] = mirrors.map { "\($0)" }
            return environment
        }

        func closure(of names: [Swift.String]) -> [Swift.String] {
            var reached: Swift.Set<Swift.String> = []
            var next = names
            while let name = next.popLast() {
                guard heads[name] != nil, reached.insert(name).inserted, let node = graph[name] else { continue }
                next += node.dependencies + node.nested
            }
            return reached.sorted()
        }

        func pin(_ root: Swift.String, to names: [Swift.String], site: Swift.String = "https://github.com") async throws(Rule::Rule.Error) {
            let members = closure(of: names)
            try Rule.Application.Compose.make(directory)
            for name in members {
                guard let head = heads[name] else { continue }
                try await Rule.Application.Sweep.fetch(name, at: head, into: directory, site: site)
                try Rule.Application.Sweep.Form.apply(to: "\(directory)/\(name)")
            }
            let repositories = members.map { "\(heads[$0]?.owner ?? Rule.organization)/\($0)" }
            let mirrors = Rule.Application.Sweep.Package.Run.mirrors(repositories, in: directory).serialize() + "\n"
            let nested = File.System.Stat.exists(at: try Rule.Application.Compose.path("\(root)/Tests/Package.swift"))
            for package in nested ? [root, "\(root)/Tests"] : [root] {
                try Rule.Application.Compose.make("\(package)/.swiftpm/configuration")
                try Rule.Application.Compose.write(mirrors, at: "\(package)/\(Self.file)")
            }
        }

        func unpin(_ root: Swift.String) {
            for package in [root, "\(root)/Tests"] { Rule.Application.Sweep.remove("\(package)/\(Self.file)") }
        }

        static func mismatch(
            in checkouts: Swift.String,
            at heads: [Swift.String: Rule.Application.Sweep.Head],
            mirrors: Swift.String = ""
        ) throws(Rule::Rule.Error) -> Swift.String? {
            guard File(try Rule.Application.Compose.path(checkouts)).stat.isDirectory else { return nil }
            let locations = try Self.locations(beside: checkouts)
            for name in try Rule.Application.Sweep.Graph.entries(of: checkouts).sorted() {
                guard let head = heads[name], !Self.foreign(locations[name], to: name, of: head.owner) else { continue }
                var want = head.sha
                if !mirrors.isEmpty, File(try Rule.Application.Compose.path("\(mirrors)/\(name)/.git")).stat.isDirectory {
                    do { want = try Git.Client().head(at: try Rule.Application.Compose.path("\(mirrors)/\(name)")).description } catch {}
                }
                var got = ""
                do { got = try Git.Client().head(at: try Rule.Application.Compose.path("\(checkouts)/\(name)")).description } catch {}
                if got != want { return "\(name) is at \(got.prefix(7)), not \(want.prefix(7))" }
            }
            return nil
        }

        private static func locations(beside checkouts: Swift.String) throws(Rule::Rule.Error) -> [Swift.String: Swift.String] {
            let folder = checkouts.split(separator: "/", omittingEmptySubsequences: false).dropLast().joined(separator: "/")
            let state = "\(folder)/workspace-state.json"
            guard File.System.Stat.exists(at: try Rule.Application.Compose.path(state)) else { return [:] }
            var locations: [Swift.String: Swift.String] = [:]
            for dependency in try Rule.Application.Sweep.read(state)["object"]["dependencies"].array ?? [] {
                guard let subpath = Swift.String(dependency["subpath"] as JSON?),
                    let location = Swift.String(dependency["packageRef"]["location"] as JSON?)
                else { continue }
                locations[subpath] = location
            }
            return locations
        }

        private static func foreign(_ location: Swift.String?, to name: Swift.String, of owner: Swift.String) -> Swift.Bool {
            guard var address = location?.lowercased(), address.hasPrefix("https://") else { return false }
            if address.hasSuffix("/") { address.removeLast() }
            if address.hasSuffix(".git") { address.removeLast(4) }
            return address != "https://github.com/\(owner)/\(name)".lowercased()
        }
    }
#endif
