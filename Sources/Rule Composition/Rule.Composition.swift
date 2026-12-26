#if Command
    package import File_System
    internal import Path
    internal import Package_Manager
    package import Package_Manager_Model
    package import Rule

    extension Rule {
        package struct Composition: Swift.Sendable {
            package let members: [Member]
            package let traits: Traits
            package let deprecations: Deprecations
            package let departures: [Departure]
            package let testing: Version.Tools?

            package init(
                _ members: [Member],
                traits: Traits = .declared,
                deprecations: Deprecations = .stated,
                testing: Version.Tools? = nil
            ) throws(Rule.Error) {
                var ordered = members.sorted { "\($0.name)" < "\($1.name)" }
                for index in ordered.indices.dropFirst() where ordered[index - 1].name == ordered[index].name {
                    throw .configuration(
                        "two checkouts are named \(ordered[index].name): \(ordered[index - 1].checkout.path) and \(ordered[index].checkout.path)"
                    )
                }
                var departures: [Departure] = []
                for member in ordered where member.manifest.targets.isEmpty {
                    departures.append(.init(member: member.name, state: .empty, detail: "it declares no target"))
                }
                ordered.removeAll { $0.manifest.targets.isEmpty }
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
                self.testing = testing
            }
        }
    }

    extension Rule.Composition {
        package static let mark = "// Written by `rule codes compose`. Do not edit: the next run writes it again."

        package static let packages = "packages"

        package static let testable = ".compose"

        package static let sources = "Composed Sources"

        package static let libraries = "Composed Libraries"

        package static let oldest: Version.Tools = .init(major: 5, minor: 9)
    }

    extension Rule.Composition {
        package func manifest(name: Package.Name) -> Swift.String {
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
                let traits = self.traits == .declared && member.traited && !member.forked ? member.optional : []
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
                text += "            ],\n            path: \(Self.literal("Tests/\(member.name)"))"
                text += tools >= .init(major: 6, minor: 0) ? ",\n            swiftSettings: [.swiftLanguageMode(.v5)]\n        ),\n" : "\n        ),\n"
            }
            text += "    ]\n)\n"
            return text
        }

        package var tools: Version.Tools {
            max(members.map(\.manifest.toolsVersion).max() ?? .init(major: 6, minor: 0), Self.oldest)
        }

        package var platforms: [Package.Platform.Deployment] {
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

        package static func literal(_ text: Swift.String) -> Swift.String {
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
        package func renamed(in member: Member) -> [Package.Target.Name] {
            var others: Swift.Set<Package.Target.Name> = []
            for other in members where other.name != member.name {
                others.formUnion(other.manifest.targets.map(\.name))
            }
            return member.tests.map(\.name).filter(others.contains).sorted { "\($0)" < "\($1)" }
        }

        package func modules(of member: Member) -> [Swift.String] {
            let renamed = Swift.Set(renamed(in: member))
            return member.tests.map { test in
                Member.module(of: renamed.contains(test.name) ? .init(_unchecked: "\(member.name) \(test.name)") : test.name)
            }
            .sorted()
        }

        static func built(_ file: File.Path, of target: Package.Manifest.Target, at directory: File.Directory) -> Swift.Bool {
            let relative = Swift.String("\(file)".dropFirst("\(directory.path)".count).drop { $0 == "/" })
            func covers(_ paths: [Swift.String]) -> Swift.Bool {
                paths.contains { path in
                    let path = Swift.String(path.reversed().drop { $0 == "/" }.reversed())
                    return relative == path || relative.hasPrefix(path + "/")
                }
            }
            guard !covers(target.exclude) else { return false }
            return target.sources.map(covers) ?? true
        }

        package func cases(of member: Member) throws(Rule.Error) -> [(module: Swift.String, cases: [Case])] {
            let renamed = Swift.Set(renamed(in: member))
            var found: [(module: Swift.String, cases: [Case])] = []
            for test in member.tests {
                let module = Member.module(of: renamed.contains(test.name) ? .init(_unchecked: "\(member.name) \(test.name)") : test.name)
                let directory = File.Directory(try Self.path("\(member.checkout.path)/\(test.path?.string ?? "Tests/\(test.name)")"))
                guard File(directory.path).stat.isDirectory else { continue }
                var texts: [Swift.String] = []
                let files: [File.Directory.Entry]
                do throws(File.Directory.Walk.Error) {
                    files = try directory.walk()
                } catch {
                    throw .filesystem("cannot list \(directory.path): \(error)")
                }
                for entry in files where entry.type == .file && Swift.String(lossy: entry.name).hasSuffix(".swift") {
                    guard let path = entry.validPath else { continue }
                    guard Self.built(path, of: test, at: directory) else { continue }
                    texts.append(try Self.text(at: path))
                }
                found.append((module, Case.cases(in: texts)))
            }
            return found.sorted { $0.module < $1.module }
        }

        package static func raised(_ manifest: Swift.String, of member: Member) -> Swift.String {
            let version = member.manifest.toolsVersion
            guard version < oldest,
                let stated = manifest.firstMatch(of: /^\/\/\s*swift-tools-version\s*:\s*([0-9]+)\.([0-9]+)(?:\.[0-9]+)?/),
                stated.1 == "\(version.major)", stated.2 == "\(version.minor)"
            else { return manifest }
            return "// swift-tools-version: \(oldest)" + manifest[stated.range.upperBound...]
        }

        package func addition(to member: Member) -> Swift.String {
            let traits = member.manifest.toolsVersion >= .init(major: 6, minor: 1)
            let names = members.map { Self.literal("\($0.name)") }.joined(separator: ", ")
            let omitted = member.omitted.map { Self.literal("\($0.name)") }.joined(separator: ", ")
            let executables = member.executables.map { Self.literal("\($0)") }.joined(separator: ", ")
            let implicit = member.implicit.map { Self.literal("\($0)") }.joined(separator: ", ")
            let renamed = renamed(in: member).map { Self.literal("\($0)") }.joined(separator: ", ")
            let raised =
                raisedTriple(of: member).map {
                    "settings.append(.unsafeFlags([\"-target\", \(Self.literal($0))], .when(platforms: [.macOS])))"
                } ?? ""
            var twins = ""
            for twin in member.twins {
                let name = Member.twin(of: twin.name)
                let module = Member.module(of: twin.name)
                let twinModule = Member.module(of: name)
                twins += "        \(Self.literal("\(twin.name)")): (\(Self.literal("\(name)")), \(Self.literal("\(module)=\(twinModule)")), "
                twins += "\(Self.literal("\(twinModule)_main"))),\n"
            }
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
                    // A macro or program target that a test imports: its twin's name, the alias and the twin's entry point.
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
                    // SwiftPM also takes as a program a target that states no type and holds a main file.
                    let programs = Swift.Set(package.targets.filter { $0.type == .executable }.map(\\.name) + [\(implicit)] as [Swift.String])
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
                            if !programs.contains(local) { dependencies.append(dependency) }
                            guard let twin = twins[local] else { continue }
                            dependencies.append(.target(name: twin.name))
                            settings.append(.unsafeFlags(["-module-alias", twin.alias]))
                        }
                        \(raised)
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
                    let sources = package.targets.filter { $0.type == .regular && !tests.contains($0.name) && !programs.contains($0.name) }.map(\\.name)
                    for target in package.targets where target.type == .macro || target.type == .executable {
                        guard let twin = twins[target.name] else { continue }
                        tests.append(twin.name)
                        package.targets.append(
                            .target(
                                name: twin.name,
                                dependencies: target.dependencies.filter { dependency in
                                    switch dependency {
                                    case .targetItem(let name, _), .byNameItem(let name, _): return !programs.contains(name)
                                    default: return true
                                    }
                                },
                                path: \(Self.literal(Self.testable + "/")) + target.name,
                                exclude: target.exclude,
                                sources: target.sources,
                                resources: target.resources,
                                publicHeadersPath: target.publicHeadersPath,
                                packageAccess: target.packageAccess,
                                cSettings: target.cSettings,
                                cxxSettings: target.cxxSettings,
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
        package func write(into directory: File.Directory) throws(Rule.Error) {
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
                        to: "\(member.checkout.path)/\(Member.folder(of: twin, at: member.checkout))"
                    )
                }
                let addition = addition(to: member)
                for manifest in member.manifests {
                    let own = try Self.text(at: try Self.path("\(member.checkout.path)/\(manifest)"))
                    try Self.write(Self.raised(own, of: member) + addition, at: try Self.path("\(package)/\(manifest)"))
                }
                guard !member.tests.isEmpty else { continue }
                try Self.make(try Self.path("\(root)/Tests/\(member.name)"))
                try Self.write(
                    Self.suite(of: member.name, cases: try cases(of: member)),
                    at: try Self.path("\(root)/Tests/\(member.name)/\(member.name).swift")
                )
            }
            try Self.make(try Self.path("\(root)/Sources/\(Self.sources)"))
            try Self.write(
                "\(Self.mark)\n// The sources are in the products this target depends on.\n",
                at: try Self.path("\(root)/Sources/\(Self.sources)/\(Self.sources).swift")
            )
            if members.contains(where: { !$0.libraries.isEmpty }) {
                try Self.make(try Self.path("\(root)/Sources/\(Self.libraries)"))
                try Self.write(
                    "\(Self.mark)\n// This program links the members' dynamic libraries, so that a build puts them beside the tests.\n",
                    at: try Self.path("\(root)/Sources/\(Self.libraries)/main.swift")
                )
            }
            try Self.write(self.manifest(name: .init(_unchecked: name)), at: try Self.path("\(root)/Package.swift"))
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

        package static func link(at link: File.Path, to target: File.Path) throws(Rule.Error) {
            do throws(File.System.Link.Symbolic.Error) {
                try File.System.Link.Symbolic.create(at: link, pointingTo: target)
            } catch {
                throw .filesystem("cannot link \(link) to \(target): \(error)")
            }
        }

        static func write(_ text: Swift.String, at file: File.Path) throws(Rule.Error) {
            do throws(File.System.Write.Atomic.Error) {
                try File(file).write.atomic(text)
            } catch {
                throw .filesystem("cannot write \(file): \(error)")
            }
        }

        package static func text(at path: File.Path) throws(Rule.Error) -> Swift.String {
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

    extension Rule.Composition {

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

        private static func root(of name: Package.Name) -> Swift.String {
            Rule.Repository.Name.namespace("\(name)") ?? "\(name)"
        }

        static func folded(_ earlier: Package.Name, _ later: Package.Name, target: Package.Target.Name) -> Package.Name {
            let (a, b) = (root(of: earlier), root(of: later))
            if a == b { return Rule.Repository.Name.namespace("\(earlier)") == nil ? earlier : later }
            if b.hasPrefix(a + "-") { return later }
            if a.hasPrefix(b + "-") { return earlier }
            let slug = "\(target)".lowercased().split(separator: " ").joined(separator: "-")
            let begins = [earlier, later].filter { slug == root(of: $0) || slug.hasPrefix("\(root(of: $0))-") }
            return begins.max { "\($0)".count < "\($1)".count } ?? later
        }
    }

    extension Rule.Composition {
        func raisedTriple(of member: Member) -> Swift.String? {
            guard let testing else { return nil }
            let stated = (member.manifest.platforms ?? []).first { $0.platform == .macOS }?.version
            if let stated, stated >= testing { return nil }
            #if arch(arm64)
                let architecture = "arm64"
            #else
                let architecture = "x86_64"
            #endif
            return "\(architecture)-apple-macosx\(testing.major).\(testing.minor)"
        }

        package static func minimum(inBuildCommands text: Swift.String) -> Version.Tools? {
            var macOS = false
            for line in text.split(whereSeparator: \.isNewline) {
                let words = line.split(separator: " ")
                if words.first == "platform" { macOS = words.last == "MACOS" }
                guard macOS, words.first == "minos", let version = words.last else { continue }
                let parts = version.split(separator: ".").map { Swift.UInt($0) }
                guard let major = parts.first ?? nil else { return nil }
                return .init(major: .init(major), minor: .init((parts.count > 1 ? parts[1] : nil) ?? 0))
            }
            return nil
        }
    }

    extension Rule.Composition {
        static let framework = "XCTest"

        package static func suite(of member: Package.Name, cases: [(module: Swift.String, cases: [Case])]) -> Swift.String {
            var text = "\(mark)\n// The tests of \(member) are in the products this target depends on.\n"
            let found = cases.filter { !$0.cases.isEmpty }
            guard !found.isEmpty else { return text }
            text += """
                // Outside Apple's platforms XCTest finds no case outside a test target's own sources, so each of its XCTest
                // cases is run from here.
                #if !canImport(ObjectiveC) && canImport(\(framework))
                import \(framework)

                """
            for (module, _) in found {
                text += "@testable import \(module)\n"
            }
            text += """

                private struct __ComposedFailure: Swift.Error, Swift.CustomStringConvertible {
                    let description: Swift.String
                }

                /// Runs a member's test as XCTest runs it, and fails or skips as it did.
                private func __composed<Case: XCTest::XCTestCase>(
                    _ type: Case.Type,
                    _ name: Swift.String,
                    _ test: @escaping (Case) -> () throws -> Swift.Void
                ) throws {
                    let inner = type.init(name: name, testClosure: { try test($0 as! Case)() })
                    inner.run()
                    guard let run = inner.testRun else { return }
                    if run.hasBeenSkipped { throw XCTest::XCTSkip("\\(type).\\(name) was skipped") }
                    if !run.hasSucceeded { throw __ComposedFailure(description: "\\(type).\\(name) failed") }
                }

                """
            for (name, module, found) in forwarded(found) {
                let type = "\(module)::\(found.name)"
                var namespace = "@MainActor\nprivate enum __\(name) {\n"
                var forwarding = "final class \(name): XCTest::XCTestCase {\n"
                forwarding += "    override class func setUp() { \(type).setUp() }\n"
                forwarding += "    override class func tearDown() { \(type).tearDown() }\n"
                for test in found.tests {
                    let reference = "\(type).\(test.name)"
                    let value = test.isAsync ? "XCTest::asyncTest(\(reference))" : reference
                    namespace += conditioned(
                        "    static nonisolated(unsafe) let \(test.name): (\(type)) -> () throws -> Swift.Void = \(value)\n",
                        test.conditions,
                        indent: "    "
                    )
                    forwarding += conditioned(
                        "    func \(test.name)() throws { try __composed(\(type).self, \(literal(test.name)), __\(name).\(test.name)) }\n",
                        test.conditions,
                        indent: "    "
                    )
                }
                text += "\n" + conditioned(namespace + "}\n\n" + forwarding + "}\n", found.conditions, indent: "")
            }
            return text + "#endif\n"
        }

        package static func forwarded(_ cases: [(module: Swift.String, cases: [Case])]) -> [(name: Swift.String, module: Swift.String, found: Case)] {
            var counted: [Swift.String: Swift.Int] = [:]
            for found in cases.flatMap(\.cases) { counted[found.name, default: 0] += 1 }
            return cases.flatMap { module, cases in
                cases.map { found in (counted[found.name, default: 0] > 1 ? "\(module)_\(found.name)" : found.name, module, found) }
            }
        }

        static func conditioned(_ text: Swift.String, _ conditions: [Swift.String], indent: Swift.String) -> Swift.String {
            guard !conditions.isEmpty else { return text }
            return "\(indent)#if \(conditions.joined(separator: " && "))\n\(text)\(indent)#endif\n"
        }
    }
#endif
