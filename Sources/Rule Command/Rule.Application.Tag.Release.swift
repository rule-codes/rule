#if Command
    import Async_Fanout
    import File_System
    import Package_Manager
    import Package_Manager_Model
    import Rule
    import Rule_Composition
    import Rule_Sweep
    import Sweep
    import Version

    extension Rule.Application.Tag {
        struct Release: Swift.Sendable, Swift.Equatable {
            var names: [Swift.String]
            var versions: [Swift.String: Version.Semantic]
            var stated: Version.Semantic?
        }
    }

    extension Rule.Application.Tag.Release {
        init(_ arguments: [Swift.String], version text: Swift.String = "") throws(Rule::Rule.Error) {
            let stated = text.isEmpty ? nil : try Self.version(text)
            var names: [Swift.String] = []
            var versions: [Swift.String: Version.Semantic] = [:]
            for argument in arguments {
                let parts = argument.split(separator: "@", maxSplits: 1, omittingEmptySubsequences: false).map(Swift.String.init)
                let version = parts.count == 2 ? try Self.version(parts[1]) : stated
                guard let version else {
                    throw .configuration("\(argument) has no version: write \(argument)@0.1.1, or give --version for every repository that states none")
                }
                names.append(parts[0])
                versions[parts[0]] = version
            }
            self.init(names: try Rule.Application.Tag.names(names), versions: versions, stated: stated)
        }

        static func version(_ text: Swift.String) throws(Rule::Rule.Error) -> Version.Semantic {
            guard let version = Version.Semantic(parsing: text) else {
                throw .configuration("a release names a semantic version, such as 0.1.0, because a manifest names it; \"\(text)\" is none")
            }
            return version
        }

        func pin(
            _ name: Swift.String,
            in listing: Rule.Application.Tag.Listing,
            beneath role: Rule.Application.Tag.Pin.Role = .outside,
            built: Swift.String? = nil
        ) throws(Rule::Rule.Error) -> Rule.Application.Tag.Pin {
            let newest = listing.newest?.version
            guard let version = versions[name] else {
                if let tag = listing.newest { return .init(name: name, sha: "\(tag.head)", role: .released, version: newest) }
                guard role == .row else { return .init(name: name, sha: listing.main, role: role) }
                guard let stated else {
                    throw .configuration("\(name) was never released, and --version gives no first version for it")
                }
                return .init(name: name, sha: built ?? listing.main, version: stated)
            }
            if let tag = listing.tag(version) { return .init(name: name, sha: "\(tag.head)", role: .released, version: version) }
            if let newest, version < newest {
                throw .configuration("\(name) \(version) comes before \(newest), which is released: the next version is made from main")
            }
            return .init(name: name, sha: built ?? listing.main, version: version, earlier: newest)
        }

        static func form(of snapshot: [Rule.Application.Tag.Pin]) -> Sweep::Sweep.Release {
            func versions(_ role: Rule.Application.Tag.Pin.Role) -> [Swift.String: Version.Semantic] {
                Swift.Dictionary(
                    snapshot.compactMap { pin in pin.role == role ? pin.version.map { (pin.name, $0) } : nil },
                    uniquingKeysWith: { first, _ in first }
                )
            }
            return .init(organization: Rule.organization, releasing: versions(.row), released: versions(.released))
        }
    }

    extension Rule.Application.Tag.Release {
        static func check(
            _ rows: [Rule::Rule.Composition.Member],
            as form: Sweep::Sweep.Release,
            in fleet: Swift.String,
            into directory: Swift.String
        ) async throws(Rule::Rule.Error) -> [Swift.String: [Swift.String]] {
            Rule.Application.Sweep.remove(directory)
            try Rule.Application.Compose.make(directory)
            let found: [Swift.Result<[Swift.String], Rule::Rule.Error>] = await Async.Fanout().map(rows) { row in
                do throws(Rule::Rule.Error) {
                    return .success(
                        try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                            try check(row, as: form, in: "\(fleet)/\(row.name)", into: "\(directory)/\(row.name)")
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

        private static func check(
            _ row: Rule::Rule.Composition.Member,
            as form: Sweep::Sweep.Release,
            in checkout: Swift.String,
            into directory: Swift.String
        ) throws(Rule::Rule.Error) -> [Swift.String] {
            try Rule.Application.Compose.make(directory)
            for file in row.manifests {
                let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(checkout)/\(file)"))
                let released: Swift.String
                do throws(Sweep::Sweep.Release.Error) {
                    released = try form.manifest(text)
                } catch {
                    return ["its manifest cannot name a version: \(error)"]
                }
                try Rule.Application.Compose.write(released, at: "\(directory)/\(file)")
            }
            let target = File.Directory(try Rule.Application.Compose.path(directory))
            let evaluation: Package.Manifest.Evaluation
            do throws(Package.Manager.Error) {
                evaluation = try Package.Manager().evaluation(at: target)
            } catch {
                return ["SwiftPM cannot read its manifest with the versions: \(error)"]
            }
            return Self.unversioned(evaluation, organization: form.organization).map {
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
