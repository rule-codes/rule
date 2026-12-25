#if Command
    import File_System
    import Package_Manager
    import Package_Manager_Model
    import Rule

    extension Rule.Application.Allocations {
        static func built(at root: File.Path, objects labels: [Swift.String]) throws(Rule::Rule.Error) -> Swift.String {
            let manifest: Package.Manifest.Evaluation
            do throws(Package.Manager.Error) {
                manifest = try Package.Manager().evaluation(at: File.Directory(root))
            } catch {
                throw .configuration("SwiftPM cannot read the manifest of \(root): \(error)")
            }
            return try built(manifest, objects: labels)
        }

        static func built(_ manifest: Package.Manifest.Evaluation, objects labels: [Swift.String]) throws(Rule::Rule.Error) -> Swift.String {
            let name = "\(manifest.name)"
            guard manifest.targets.contains(where: { $0.kind == .regular }), !labels.contains(where: { package(of: $0) == name }) else { return name }
            throw .configuration("no release object file belongs to the package \(name), so no function of it was read")
        }
    }
#endif
