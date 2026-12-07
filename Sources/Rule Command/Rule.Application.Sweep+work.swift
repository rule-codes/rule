import Async_Fanout
import File_System
import Git
import JSON
import Rule_Composition
public import Rule_Model
import Rule_Sweep

extension Rule.Application.Sweep {
    /// The JSON a file of the work directory holds.
    static func read(_ file: Swift.String) throws(Rule_Model::Rule.Error) -> JSON {
        let text = try Rule_Model::Rule.Composition.text(at: try Rule.Application.Compose.path(file))
        do throws(JSON.Error) {
            return try JSON.parse(text)
        } catch {
            throw .configuration("\(file) is not JSON: \(error)")
        }
    }

    /// The lines of a JSON Lines file, each parsed; a file that is not there has none.
    static func lines(_ file: Swift.String) throws(Rule_Model::Rule.Error) -> [JSON] {
        let path = try Rule.Application.Compose.path(file)
        guard File.System.Stat.exists(at: path) else { return [] }
        var lines: [JSON] = []
        for line in try Rule_Model::Rule.Composition.text(at: path).split(separator: "\n") where !line.isEmpty {
            do throws(JSON.Error) {
                lines.append(try JSON.parse(Swift.String(line)))
            } catch {
                throw .configuration("a line of \(file) is not JSON: \(error)")
            }
        }
        return lines
    }

    /// The heads of `heads.json`, `[{"name", "sha"}]`, by name.
    static func heads(_ file: Swift.String) throws(Rule_Model::Rule.Error) -> [Swift.String: Swift.String] {
        var heads: [Swift.String: Swift.String] = [:]
        for head in try read(file).array ?? [] { heads[Swift.String(head["name"])] = Swift.String(head["sha"]) }
        return heads
    }

    /// The nodes of `graph.json`.
    static func graph(_ file: Swift.String) throws(Rule_Model::Rule.Error) -> [Rule_Model::Rule.Composition.Plan.Node] {
        (try read(file).array ?? []).map(Rule_Model::Rule.Composition.Plan.Node.init(json:))
    }

    /// A checkout of `<organization>/<name>` at `sha`, one commit deep, in `<directory>/<name>`, with a branch
    /// `main` at that commit; four attempts, 5, 10 and 15 seconds apart on `clock`. A checkout already there is
    /// kept. A failed last attempt leaves nothing, which a caller would take for a checkout.
    static func fetch(
        _ name: Swift.String,
        at sha: Swift.String,
        into directory: Swift.String,
        clock: some Swift.Clock<Swift.Duration> = Swift.ContinuousClock()
    ) async throws(Rule_Model::Rule.Error) {
        let root = "\(directory)/\(name)"
        guard !File(try Rule.Application.Compose.path("\(root)/.git")).stat.isDirectory else { return }
        guard let object = Git.Object.ID(rawValue: sha) else { throw .repository("\(sha) is not the commit of \(name)") }
        let path = try Rule.Application.Compose.path(root)
        var last = ""
        for attempt in 1...4 {
            do throws(Rule_Model::Rule.Error) {
                try await Rule.Application.Compose.blocking { () throws(Rule_Model::Rule.Error) in
                    remove(root)
                    try Rule.Application.Compose.make(root)
                    do throws(Git.Client.Error) {
                        let client = Git.Client()
                        try client.initialize(at: path, worktree: .created)
                        try client.fetch(
                            "https://github.com/\(Rule.organization)/\(name)",
                            object: object,
                            into: try Self.reference("refs/remotes/origin/main"),
                            depth: .one,
                            at: path
                        )
                        try client.checkout(detached: object, at: path)
                        try client.branch("main", at: object, in: path)
                    } catch {
                        throw .repository("\(error)")
                    }
                }
                return
            } catch {
                last = "\(error)"
            }
            if attempt < 4 { try? await clock.sleep(for: .seconds(attempt * 5)) }
        }
        remove(root)
        throw .repository("cannot fetch \(Rule.organization)/\(name) at \(sha): \(last)")
    }

    /// A ref name the sweep writes, which is always valid.
    static func reference(_ name: Swift.String) throws(Git.Client.Error) -> Git.Ref.Name {
        do throws(Git.Ref.Name.Error) {
            return try Git.Ref.Name(name)
        } catch {
            throw .object(name)
        }
    }

    /// Removes a file or directory with what it holds, when it is there.
    static func remove(_ text: Swift.String) {
        guard let path = try? Rule.Application.Compose.path(text), File.System.Stat.exists(at: path) else { return }
        try? File.System.Delete.delete(at: path, contents: .deleted)
    }
}

extension Rule.Application.Sweep {
    /// Fetches each of `names` at its head, 16 at a time, into `directory`; the names that could not be fetched,
    /// each with its error.
    static func fetch(
        _ names: [Swift.String],
        heads: [Swift.String: Swift.String],
        into directory: Swift.String
    ) async -> [(name: Swift.String, error: Swift.String)] {
        let outcomes: [Swift.String?] = await Async.Fanout(jobs: 16).map(names) { name in
            guard let sha = heads[name] else { return "the heads do not name it" }
            do throws(Rule_Model::Rule.Error) {
                try await fetch(name, at: sha, into: directory)
                return nil
            } catch {
                return "\(error)"
            }
        }
        return zip(names, outcomes).compactMap { name, error in error.map { (name, $0) } }
    }
}
