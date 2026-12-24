#if Command
    import Async_Fanout
    import File_System
    import Package_Manager
    import Package_Manager_Model
    import Rule
    import Rule_Composition
    import Sweep

    extension Rule.Application.Tag {
        struct Release: Swift.Sendable, Swift.Equatable {
            var version: Swift.String
            var organization: Swift.String
        }
    }

    extension Rule.Application.Tag.Release {
        init(_ version: Swift.String, organization: Swift.String = Rule.organization) throws(Rule::Rule.Error) {
            let core = version.prefix { $0 != "-" && $0 != "+" }.split(separator: ".", omittingEmptySubsequences: false)
            let numbers = core.allSatisfy { !$0.isEmpty && $0.utf8.allSatisfy { $0 >= Swift.UInt8(ascii: "0") && $0 <= Swift.UInt8(ascii: "9") } }
            guard core.count == 3, numbers, !version.contains("\""), !version.contains("\\") else {
                throw .configuration("--version is a semantic version, such as 0.1.0, because a manifest names it; \"\(version)\" is none")
            }
            self.init(version: version, organization: organization)
        }

        var requirement: Swift.String { released.requirement }

        func manifest(_ text: Swift.String) -> Swift.String {
            released.manifest(text)
        }

        private var released: Sweep::Sweep.Release { .init(version: version, organization: organization) }
    }

    extension Rule.Application.Tag.Release {
        func check(
            _ rows: [Rule::Rule.Composition.Member],
            in fleet: Swift.String,
            into directory: Swift.String
        ) async throws(Rule::Rule.Error) -> [Swift.String: [Swift.String]] {
            Rule.Application.Sweep.remove(directory)
            try Rule.Application.Compose.make(directory)
            let found: [Swift.Result<[Swift.String], Rule::Rule.Error>] = await Async.Fanout().map(rows) { row in
                do throws(Rule::Rule.Error) {
                    return .success(
                        try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                            try check(row, in: "\(fleet)/\(row.name)", into: "\(directory)/\(row.name)")
                        }
                    )
                } catch {
                    return .failure(error)
                }
            }
            var reasons: [Swift.String: [Swift.String]] = [:]
            for (row, result) in zip(rows, found) {
                switch result {
                case .success(let found): reasons["\(row.name)"] = found
                case .failure(let error): throw error
                }
            }
            return reasons
        }

        private func check(
            _ row: Rule::Rule.Composition.Member,
            in checkout: Swift.String,
            into directory: Swift.String
        ) throws(Rule::Rule.Error) -> [Swift.String] {
            try Rule.Application.Compose.make(directory)
            for file in row.manifests {
                let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(checkout)/\(file)"))
                try Rule.Application.Compose.write(manifest(text), at: "\(directory)/\(file)")
            }
            let target = File.Directory(try Rule.Application.Compose.path(directory))
            let evaluation: Package.Manifest.Evaluation
            do throws(Package.Manager.Error) {
                evaluation = try Package.Manager().evaluation(at: target)
            } catch {
                return ["SwiftPM cannot read its manifest with the versions: \(error)"]
            }
            return Self.unversioned(evaluation, organization: organization).map {
                "its manifest names \($0) by branch or revision also after the versions were written"
            }
        }

        static func unversioned(_ evaluation: Package.Manifest.Evaluation, organization: Swift.String) -> [Swift.String] {
            var names: Swift.Set<Swift.String> = []
            for dependency in evaluation.dependencies {
                guard case .sourceControl(_, .remote(let address), let requirement) = dependency.source else { continue }
                switch requirement {
                case .branch, .revision:
                    names.formUnion(Rule::Rule.Composition.repositories(of: organization, namedIn: "\"\(address)\""))

                default:
                    break
                }
            }
            return names.sorted()
        }
    }
#endif
