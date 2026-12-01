import File_System
public import Institute_Model
import Package_Manager

extension Institute.Composition {
    /// What the composition adds to the end of a member's manifest.
    ///
    /// The manifest above it is the checkout's own, so its settings, traits, macros, resources and conditions are
    /// what the member states. The addition changes four things. A dependency on another member is by path. A
    /// test target is a library target named after the member, so that two members may have a test target of one
    /// name and so that the root package can depend on it. A macro target that a test imports has a twin: a
    /// library target over the same files, which the test's sources reach under the macro's module name. And two
    /// products are added: the member's sources and its tests.
    public func addition(to member: Member) -> Swift.String {
        let traits = member.manifest.toolsVersion >= .init(major: 6, minor: 1)
        let names = members.map { Self.literal("\($0.name)") }.joined(separator: ", ")
        let omitted = member.omitted.map { Self.literal("\($0.name)") }.joined(separator: ", ")
        var twins = ""
        for twin in member.twins {
            let name = Member.twin(of: twin.name)
            let module = Member.module(of: twin.name)
            let twinModule = Member.module(of: name)
            twins += "        \(Self.literal("\(twin.name)")): (\(Self.literal("\(name)")), \(Self.literal("\(module)=\(twinModule)")), "
            twins += "\(Self.literal("\(twinModule)_main"))),\n"
        }
        return """


            \(Self.mark)
            // Everything above this line is the manifest of \(member.checkout.path).
            do {
                let members: Swift.Set<Swift.String> = [\(names)]
                let omitted: Swift.Set<Swift.String> = [\(omitted)]
                // A macro target that a test imports: its twin's name, the alias and the twin's entry point.
                let twins: [Swift.String: (name: Swift.String, alias: Swift.String, entry: Swift.String)] = [
            \(twins.isEmpty ? "        :\n" : twins)    ]
                package.dependencies = package.dependencies.map { dependency in
                    switch dependency.kind {
                    case .sourceControl(_, let location, _):
                        var name = Swift.String(location.split(separator: "/").last ?? "").lowercased()
                        if name.hasSuffix(".git") { name.removeLast(4) }
                        guard members.contains(name) else { return dependency }
                        return .package(path: "../\\(name)"\(traits ? ", traits: dependency.traits" : ""))
                    case .fileSystem(_, let path):
                        let name = Swift.String(path.split(separator: "/").last ?? "").lowercased()
                        if members.contains(name) {
                            return .package(path: "../\\(name)"\(traits ? ", traits: dependency.traits" : ""))
                        }
                        guard !path.hasPrefix("/") else { return dependency }
                        return .package(path: \(Self.literal("\(member.checkout.path)/")) + path\(traits ? ", traits: dependency.traits" : ""))
                    default:
                        return dependency
                    }
                }
                var tests: [Swift.String] = []
                package.targets = package.targets.compactMap { target in
                    guard target.type == .test else { return target }
                    guard !omitted.contains(target.name) else { return nil }
                    let name = \(Self.literal("\(member.name) ")) + target.name
                    tests.append(name)
                    var dependencies = target.dependencies
                    var settings = target.swiftSettings ?? []
                    for dependency in target.dependencies {
                        let local: Swift.String
                        switch dependency {
                        case .targetItem(let name, _): local = name
                        case .byNameItem(let name, _): local = name
                        default: continue
                        }
                        guard let twin = twins[local] else { continue }
                        dependencies.append(.target(name: twin.name))
                        settings.append(.unsafeFlags(["-module-alias", twin.alias]))
                    }
                    return .target(
                        name: name,
                        dependencies: dependencies,
                        path: target.path ?? "Tests/\\(target.name)",
                        exclude: target.exclude,
                        sources: target.sources,
                        resources: target.resources,
                        publicHeadersPath: target.publicHeadersPath,
                        packageAccess: target.packageAccess,
                        cSettings: target.cSettings,
                        cxxSettings: target.cxxSettings,
                        swiftSettings: settings,
                        linkerSettings: target.linkerSettings,
                        plugins: target.plugins
                    )
                }
                let sources = package.targets.filter { $0.type == .regular && !tests.contains($0.name) }.map(\\.name)
                for target in package.targets where target.type == .macro {
                    guard let twin = twins[target.name] else { continue }
                    tests.append(twin.name)
                    package.targets.append(
                        .target(
                            name: twin.name,
                            dependencies: target.dependencies,
                            path: \(Self.literal(Self.testable + "/")) + target.name,
                            exclude: target.exclude,
                            sources: target.sources,
                            packageAccess: target.packageAccess,
                            swiftSettings: (target.swiftSettings ?? []) + [
                                .unsafeFlags(["-Xfrontend", "-entry-point-function-name", "-Xfrontend", twin.entry])
                            ],
                            linkerSettings: target.linkerSettings,
                            plugins: target.plugins
                        )
                    )
                }
                if !sources.isEmpty {
                    package.products.append(.library(name: \(Self.literal("\(member.sourcesProduct)")), targets: sources))
                }
                if !tests.isEmpty {
                    package.products.append(.library(name: \(Self.literal("\(member.testsProduct)")), targets: tests))
                }
            }

            """
    }
}
