public import File_System
public import Package_Manager
public import Rule_Model

extension Rule {
    /// One package over many checkouts, so that one `swift build` builds all of them and one `swift test` runs all
    /// of their tests.
    ///
    /// SwiftPM builds and runs the test targets of the root package only, and it gives every target of a package
    /// that package's name, which decides what `package` and `@retroactive` mean. So each member stays a package of
    /// its own: a directory named after it that holds links to the checkout's files and the checkout's manifest
    /// with an addition at its end. The addition names the other members by path, turns every test target into a
    /// library target, and adds products: the member's sources, its tests, and one for each executable target
    /// that has none. The root package depends on every member by path and holds one target over all the sources
    /// and executables and one test target for each member, named after it, so that a failing test run names its
    /// package.
    public struct Composition: Swift.Sendable {
        /// The members, in the order of their names.
        public let members: [Member]
        public let traits: Traits
        public let deprecations: Deprecations
        /// The members left out because two members declare a target of one name, and those that depend on them,
        /// in the order they were left out.
        public let departures: [Departure]

        /// Two members that declare a target of one name, other than a test target, cannot both be in the graph:
        /// SwiftPM allows one module of a name. One of them leaves, with every member that depends on it, directly
        /// or not, since it would otherwise come by its address and declare the name again. While one package is
        /// folded into another both are public for a while, so the one that leaves is the folded one: of two names
        /// where one is the other with a suffix (`bit` and `bit-pattern`), the longer; else the one whose name
        /// begins the target's name in lower case with hyphens (`predecessor` for "Predecessor Test Support"),
        /// the longer if both do; else the later name.
        ///
        /// - Throws: `.configuration` when two checkouts have one name.
        public init(_ members: [Member], traits: Traits = .declared, deprecations: Deprecations = .stated) throws(Rule.Error) {
            var ordered = members.sorted { "\($0.name)" < "\($1.name)" }
            for index in ordered.indices.dropFirst() where ordered[index - 1].name == ordered[index].name {
                throw .configuration(
                    "two checkouts are named \(ordered[index].name): \(ordered[index - 1].checkout.path) and \(ordered[index].checkout.path)"
                )
            }
            var departures: [Departure] = []
            while let (kept, folded, target) = Self.clash(in: ordered) {
                departures.append(
                    .init(
                        member: folded,
                        state: .excepted,
                        detail: "\(kept) also declares its target \"\(target)\"; \(folded) is left out"
                    )
                )
                for dependent in Self.dependents(of: [folded], among: ordered) {
                    departures.append(
                        .init(
                            member: dependent,
                            state: .notbuilt,
                            detail: "it depends on \(folded), which is left out: \(kept) also declares its target \"\(target)\""
                        )
                    )
                }
                let leaving = Swift.Set(departures.map { "\($0.member)" })
                ordered.removeAll { leaving.contains("\($0.name)") }
            }
            self.members = ordered
            self.traits = traits
            self.deprecations = deprecations
            self.departures = departures
        }

        /// The first two members, in the order of their names, that declare a target of one name that is not a
        /// test target: the one that stays, the one that leaves, and the name.
        static func clash(in members: [Member]) -> (kept: Package.Name, folded: Package.Name, target: Package.Target.Name)? {
            var owners: [Package.Target.Name: Package.Name] = [:]
            for member in members {
                for target in member.manifest.targets where target.kind != .test {
                    guard let owner = owners[target.name] else {
                        owners[target.name] = member.name
                        continue
                    }
                    let folded = folded(owner, member.name, target: target.name)
                    return (folded == owner ? member.name : owner, folded, target.name)
                }
            }
            return nil
        }

        /// Of two members that declare one target, the one that is folded into the other. `later` follows `earlier`
        /// in the order of names.
        static func folded(_ earlier: Package.Name, _ later: Package.Name, target: Package.Target.Name) -> Package.Name {
            let (a, b) = ("\(earlier)", "\(later)")
            if b.hasPrefix(a + "-") { return later }
            if a.hasPrefix(b + "-") { return earlier }
            let slug = "\(target)".lowercased().split(separator: " ").joined(separator: "-")
            let begins = [earlier, later].filter { slug == "\($0)" || slug.hasPrefix("\($0)-") }
            return begins.max { "\($0)".count < "\($1)".count } ?? later
        }
    }
}

extension Rule.Composition {
    /// A line of every file the composition writes. A directory whose `Package.swift` lacks it is not a
    /// composition, and is not written over.
    public static let mark = "// Written by `rule codes compose`. Do not edit: the next run writes it again."

    /// The directory of the composition that holds one package for each member.
    public static let packages = "packages"

    /// The directory of a member's package that holds the links to the macro targets its tests import.
    public static let testable = ".compose"

    /// The name of the root package's target that depends on every member's sources.
    public static let sources = "Composed Sources"

    /// The name of the root package's program that links every member's dynamic libraries, so that a build puts
    /// them beside the test binary. It is a program and not a target the tests depend on: a library linked into
    /// the test binary would be loaded by every test, and one that interposes functions would change them all.
    public static let libraries = "Composed Libraries"
}

extension Rule.Composition {
    /// The manifest of the root package: every member by path with every trait it declares, one target over every
    /// member's sources and executables, one program that links every member's dynamic libraries, and one test target for each member that has tests, which depends on the
    /// member's executables too: a build of that one target puts the helper programs of its tests beside it.
    ///
    /// GAP(package-manager): a manifest written from a value belongs beside `Package.Manifest.Redirection.clause`.
    ///
    /// - Parameter name: The root package's name. It is the name of the composition's directory, which is the
    ///   package's identity.
    public func manifest(name: Package.Name) -> Swift.String {
        var text = """
            // swift-tools-version: \(tools)
            \(Self.mark)

            import PackageDescription

            let package = Package(
                name: \(Self.literal("\(name)")),

            """
        let platforms = platforms
        if !platforms.isEmpty {
            text += "    platforms: [\n"
            for platform in platforms {
                text += "        .\(platform.platform)(\(Self.literal("\(platform.version)"))),\n"
            }
            text += "    ],\n"
        }
        text += "    dependencies: [\n"
        for member in members {
            let declared = member.manifest.traits.map { "\($0.name)" }.filter { $0 != "default" }.sorted()
            let traits = self.traits == .declared && member.traited ? declared : []
            let stated = ([".defaults"] + traits.map(Self.literal)).joined(separator: ", ")
            text += "        .package(path: \(Self.literal("\(Self.packages)/\(member.name)"))"
            text += traits.isEmpty ? "),\n" : ", traits: [\(stated)]),\n"
        }
        text += "    ],\n    targets: [\n"
        text += "        .target(\n            name: \(Self.literal(Self.sources)),\n            dependencies: [\n"
        for member in members {
            if member.hasSources {
                text += Self.product(member.products.sources, of: member)
            }
            for executable in member.executables {
                text += Self.product(executable, of: member)
            }
        }
        text += "            ],\n            path: \(Self.literal("Sources/\(Self.sources)"))\n        ),\n"
        let libraries = members.flatMap { member in member.libraries.map { (member, $0) } }
        if !libraries.isEmpty {
            text += "        .executableTarget(\n            name: \(Self.literal(Self.libraries)),\n            dependencies: [\n"
            for (member, library) in libraries {
                text += Self.product(library, of: member)
            }
            text += "            ],\n            path: \(Self.literal("Sources/\(Self.libraries)"))\n        ),\n"
        }
        for member in members where !member.tests.isEmpty {
            text += "        .testTarget(\n            name: \(Self.literal("\(member.suite)")),\n            dependencies: [\n"
            text += Self.product(member.products.tests, of: member)
            for executable in member.executables {
                text += Self.product(executable, of: member)
            }
            text += "            ],\n            path: \(Self.literal("Tests/\(member.name)"))\n        ),\n"
        }
        text += "    ]\n)\n"
        return text
    }

    /// The highest tools version of the members: the root package's own.
    public var tools: Version.Tools {
        members.map(\.manifest.toolsVersion).max() ?? .init(major: 6, minor: 0)
    }

    /// For each platform a member states, the highest of the versions the members state: a package cannot depend
    /// on one that needs a later version than its own.
    public var platforms: [Package.Platform.Deployment] {
        var highest: [Package.Platform: Version.Tools] = [:]
        for member in members {
            for stated in member.manifest.platforms ?? [] {
                if let known = highest[stated.platform], known >= stated.version { continue }
                highest[stated.platform] = stated.version
            }
        }
        return highest.keys.sorted { "\($0)" < "\($1)" }.compactMap { platform in
            highest[platform].map { .init(platform: platform, version: $0) }
        }
    }

    private static func product(_ product: Package.Product.Name, of member: Member) -> Swift.String {
        "                .product(name: \(literal("\(product)")), package: \(literal("\(member.name)"))),\n"
    }

    /// A text as a string literal of Swift.
    ///
    /// GAP(package-manager): `Package.Manifest.Redirection.clause(path:)` escapes the same way, for a path only.
    static func literal(_ text: Swift.String) -> Swift.String {
        var literal = "\""
        for character in text {
            switch character {
            case "\\": literal += "\\\\"
            case "\"": literal += "\\\""
            case "\n": literal += "\\n"
            default: literal.append(character)
            }
        }
        return literal + "\""
    }
}

extension Rule.Composition {
    /// The test targets of a member whose name another member's target has too, in the order of their names.
    public func renamed(in member: Member) -> [Package.Target.Name] {
        var others: Swift.Set<Package.Target.Name> = []
        for other in members where other.name != member.name {
            others.formUnion(other.manifest.targets.map(\.name))
        }
        return member.tests.map(\.name).filter(others.contains).sorted { "\($0)" < "\($1)" }
    }

    /// The modules of a member's tests in the composition, in the order of their names: what `swift test
    /// --filter` selects the member's tests by.
    public func modules(of member: Member) -> [Swift.String] {
        let renamed = Swift.Set(renamed(in: member))
        return member.tests.map { test in
            Member.module(of: renamed.contains(test.name) ? .init(_unchecked: "\(member.name) \(test.name)") : test.name)
        }
        .sorted()
    }

    /// What the composition adds to the end of a member's manifest.
    ///
    /// The manifest above it is the checkout's own, so its settings, traits, macros, resources and conditions are
    /// what the member states. The addition changes five things. A dependency on another member is by path. A
    /// test target is a library target, so that the root package can depend on it; it keeps its name, because a test
    /// may name its own module, unless another member has a target of that name. A test target's dependency on an
    /// executable target is taken away, because a library target cannot link a program; the root package depends
    /// on the program instead, so it is built before the tests run. A macro target that a test imports has a twin:
    /// a library target over the same files, which the test's sources reach under the macro's module name. And
    /// products are added: the member's sources, its tests, and one for each executable target that has none.
    public func addition(to member: Member) -> Swift.String {
        let traits = member.manifest.toolsVersion >= .init(major: 6, minor: 1)
        let names = members.map { Self.literal("\($0.name)") }.joined(separator: ", ")
        let omitted = member.omitted.map { Self.literal("\($0.name)") }.joined(separator: ", ")
        let executables = member.executables.map { Self.literal("\($0)") }.joined(separator: ", ")
        let renamed = renamed(in: member).map { Self.literal("\($0)") }.joined(separator: ", ")
        var twins = ""
        for twin in member.twins {
            let name = Member.twin(of: twin.name)
            let module = Member.module(of: twin.name)
            let twinModule = Member.module(of: name)
            twins += "        \(Self.literal("\(twin.name)")): (\(Self.literal("\(name)")), \(Self.literal("\(module)=\(twinModule)")), "
            twins += "\(Self.literal("\(twinModule)_main"))),\n"
        }
        // After the member's own settings, so that it also holds where the member treats warnings as errors.
        let lenient =
            deprecations == .warnings && member.manifest.toolsVersion >= .init(major: 6, minor: 2)
            ? "for target in package.targets where ![.system, .binary, .plugin].contains(target.type) {\n"
                + "        target.swiftSettings = (target.swiftSettings ?? []) + [.treatWarning(\"DeprecatedDeclaration\", as: .warning)]\n"
                + "    }"
            : ""
        return """


            \(Self.mark)
            // Everything above this line is the manifest of \(member.checkout.path).
            do {
                let members: Swift.Set<Swift.String> = [\(names)]
                let omitted: Swift.Set<Swift.String> = [\(omitted)]
                // The test targets whose name another member has too: each takes this member's name before its own.
                let renamed: Swift.Set<Swift.String> = [\(renamed)]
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
                // The executable products the root package depends on. SwiftPM gives an executable target a product
                // of its own in a root package only, so each that has none gets one here.
                let executables: [Swift.String] = [\(executables)]
                let programs = Swift.Set(package.targets.filter { $0.type == .executable }.map(\\.name))
                let declared = Swift.Set(package.products.map(\\.name))
                for executable in executables where !declared.contains(executable) && programs.contains(executable) {
                    package.products.append(.executable(name: executable, targets: [executable]))
                }
                \(lenient)
                var tests: [Swift.String] = []
                package.targets = package.targets.compactMap { target in
                    guard target.type == .test else { return target }
                    guard !omitted.contains(target.name) else { return nil }
                    let name = renamed.contains(target.name) ? \(Self.literal("\(member.name) ")) + target.name : target.name
                    tests.append(name)
                    var dependencies: [Target.Dependency] = []
                    var settings = target.swiftSettings ?? []
                    for dependency in target.dependencies {
                        let local: Swift.String
                        switch dependency {
                        case .targetItem(let name, _): local = name
                        case .byNameItem(let name, _): local = name
                        default:
                            dependencies.append(dependency)
                            continue
                        }
                        // A library target cannot link a program: the root package depends on it instead.
                        guard !programs.contains(local) else { continue }
                        dependencies.append(dependency)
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
                    package.products.append(.library(name: \(Self.literal("\(member.products.sources)")), targets: sources))
                }
                if !tests.isEmpty {
                    package.products.append(.library(name: \(Self.literal("\(member.products.tests)")), targets: tests))
                }
            }

            """
    }
}

extension Rule.Composition {
    /// Writes the composition into a directory, which it makes when it is not there.
    ///
    /// What an earlier run wrote there is written again: the root manifest, `Sources`, `Tests` and the members'
    /// packages. Everything else stays, so that the build directory serves the next build.
    ///
    /// - Throws: `.configuration` when the directory holds a `Package.swift` that this command did not write, or
    ///   when a member has the directory's name; `.filesystem` when a file cannot be read, written or linked.
    public func write(into directory: File.Directory) throws(Rule.Error) {
        let root = "\(directory.path)"
        let name = Swift.String(root.split(separator: "/").last ?? "")
        guard !name.isEmpty else {
            throw .configuration("\(root) has no name to give the package")
        }
        guard !members.contains(where: { "\($0.name)" == name.lowercased() }) else {
            throw .configuration(
                "the directory \(root) has the name of the member \(name.lowercased()); give the composition another name"
            )
        }
        let manifest = try Self.path("\(root)/Package.swift")
        if File(manifest).stat.isFile {
            guard try Self.text(at: manifest).contains(Self.mark) else {
                throw .configuration("\(manifest) was not written by this command; it is not written over")
            }
        }
        try Self.make(directory.path)
        for stale in [Self.packages, "Sources", "Tests"] {
            let path = try Self.path("\(root)/\(stale)")
            guard File.System.Stat.exists(at: path) else { continue }
            do throws(File.System.Delete.Error) {
                try File.System.Delete.delete(at: path, contents: true ? .deleted : .kept)
            } catch {
                throw .filesystem("cannot remove \(path): \(error)")
            }
        }
        for member in members {
            let package = "\(root)/\(Self.packages)/\(member.name)"
            try Self.make(try Self.path(package))
            for entry in member.linked {
                try Self.link(at: "\(package)/\(entry)", to: "\(member.checkout.path)/\(entry)")
            }
            let twins = member.twins
            if !twins.isEmpty {
                try Self.make(try Self.path("\(package)/\(Self.testable)"))
            }
            for twin in twins {
                try Self.link(
                    at: "\(package)/\(Self.testable)/\(twin.name)",
                    to: "\(member.checkout.path)/\(twin.path?.string ?? "Sources/\(twin.name)")"
                )
            }
            let addition = addition(to: member)
            for manifest in member.manifests {
                let own = try Self.text(at: try Self.path("\(member.checkout.path)/\(manifest)"))
                try Self.write(own + addition, at: "\(package)/\(manifest)")
            }
            guard !member.tests.isEmpty else { continue }
            try Self.make(try Self.path("\(root)/Tests/\(member.name)"))
            try Self.write(
                "\(Self.mark)\n// The tests of \(member.name) are in the products this target depends on.\n",
                at: "\(root)/Tests/\(member.name)/\(member.name).swift"
            )
        }
        try Self.make(try Self.path("\(root)/Sources/\(Self.sources)"))
        try Self.write(
            "\(Self.mark)\n// The sources are in the products this target depends on.\n",
            at: "\(root)/Sources/\(Self.sources)/\(Self.sources).swift"
        )
        if members.contains(where: { !$0.libraries.isEmpty }) {
            try Self.make(try Self.path("\(root)/Sources/\(Self.libraries)"))
            try Self.write(
                "\(Self.mark)\n// This program links the members' dynamic libraries, so that a build puts them beside the tests.\n",
                at: "\(root)/Sources/\(Self.libraries)/main.swift"
            )
        }
        try Self.write(self.manifest(name: .init(_unchecked: name)), at: "\(root)/Package.swift")
    }
}

extension Rule.Composition {
    static func path(_ text: Swift.String) throws(Rule.Error) -> File.Path {
        do throws(File.Path.Error) {
            return try File.Path(text)
        } catch {
            throw .filesystem("\(text) is not a path: \(error)")
        }
    }

    static func make(_ path: File.Path) throws(Rule.Error) {
        do throws(File.System.Create.Directory.Error) {
            try File.Directory(path).create.recursive()
        } catch {
            throw .filesystem("cannot create \(path): \(error)")
        }
    }

    static func link(at link: Swift.String, to target: Swift.String) throws(Rule.Error) {
        let from = try path(link)
        let destination = try path(target)
        do throws(File.System.Link.Symbolic.Error) {
            try File.System.Link.Symbolic.create(at: from, pointingTo: destination)
        } catch {
            throw .filesystem("cannot link \(link) to \(target): \(error)")
        }
    }

    static func write(_ text: Swift.String, at file: Swift.String) throws(Rule.Error) {
        let path = try path(file)
        do throws(File.System.Write.Atomic.Error) {
            try File(path).write.atomic(text)
        } catch {
            throw .filesystem("cannot write \(file): \(error)")
        }
    }

    public static func text(at path: File.Path) throws(Rule.Error) -> Swift.String {
        do throws(Either<File.System.Read.Full.Error, Never>) {
            return try File(path).read.full { bytes in
                var storage = [Byte]()
                storage.reserveCapacity(bytes.count)
                for index in bytes.indices {
                    storage.append(bytes[index])
                }
                return Swift.String(decoding: storage, as: Swift.UTF8.self)
            }
        } catch {
            throw .filesystem("cannot read \(path): \(error)")
        }
    }
}
