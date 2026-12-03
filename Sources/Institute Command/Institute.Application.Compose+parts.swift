import Async_Fanout
import File_System
import Institute_Composition
public import Institute_Model
import Institute_Repository_Policy

extension Institute.Application.Compose {
    /// What the plan needs of each member: its layer from its `.github/metadata.yaml`, the Swift files under its
    /// `Sources` and `Tests`, and the members it depends on.
    static func nodes(of members: [Institute.Composition.Member]) async throws(Institute.Error) -> [Institute.Composition.Plan.Node] {
        let names = Swift.Set(members.map { "\($0.name)" })
        let counted: [Swift.Result<Swift.Int, Institute.Error>] = await Async.Fanout().mapAsync(members) { member in
            do throws(Institute.Error) {
                return .success(try await blocking { () throws(Institute.Error) in try files(in: member) })
            } catch {
                return .failure(error)
            }
        }
        var nodes: [Institute.Composition.Plan.Node] = []
        for (member, count) in zip(members, counted) {
            let files: Swift.Int
            switch count {
            case .success(let value): files = value
            case .failure(let error): throw error
            }
            nodes.append(
                .init(
                    name: "\(member.name)",
                    layer: Institute.Layer(name: Institute.Repository.Policy.Deviation.read(root: "\(member.checkout.path)").layer),
                    files: files,
                    dependencies: member.dependencies.filter(names.contains).sorted()
                )
            )
        }
        return nodes
    }

    /// The Swift files under a member's `Sources` and `Tests`.
    private static func files(in member: Institute.Composition.Member) throws(Institute.Error) -> Swift.Int {
        var count = 0
        for directory in ["Sources", "Tests"] {
            let root = try path("\(member.checkout.path)/\(directory)")
            guard File(root).stat.isDirectory else { continue }
            do throws(File.Directory.Walk.Error) {
                try File.Directory(root).walk.files { file in
                    if "\(file.path)".hasSuffix(".swift") { count += 1 }
                    return .continue
                }
            } catch {
                throw .filesystem("cannot list \(root): \(error)")
            }
        }
        return count
    }
}
